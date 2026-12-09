// Runs from the protected base. Read candidate files as data; never execute their contents.
import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { pathToFileURL } from 'node:url';

const repository = 'privy-io/privy-ios';
const publisher = 'publisher-blobby[bot]';
const stable = /^\d+\.\d+\.\d+$/;
const versionPattern = /^\d+\.\d+\.\d+(?:-(?:rc|beta)\.\d+)?$/;
const shaPattern = /^[0-9a-f]{40}$/;
const requireThat = (condition, message) => { if (!condition) throw new Error(message); };

async function api(path, options = {}) {
  const response = await fetch(`https://api.github.com/repos/${repository}/${path}`, {
    method: options.body ? 'POST' : 'GET',
    headers: { authorization: `Bearer ${(options.body ? process.env.GH_TOKEN : process.env.GH_READ_TOKEN || process.env.GH_TOKEN)}`, 'content-type': 'application/json' },
    body: JSON.stringify(options.body),
  });
  if (options.optional && response.status === 404) return null;
  if (!response.ok) throw new Error(`${path}: ${response.status} ${await response.text()}`);
  return response.json();
}

export async function validate({ event, mode }, get = api) {
  const dispatched = mode === 'tag-only';
  let version, variant, branch, sha, target;
  if (dispatched) {
    requireThat(event.sender.login === publisher, 'Unexpected dispatch sender');
    ({ version, variant, sha } = event.client_payload);
    requireThat(versionPattern.test(version) && ['binary', 'source'].includes(variant), 'Invalid release payload');
    branch = `release/tag-${variant}-${version}`;
    target = sha;
  } else {
    const pr = event.pull_request;
    requireThat(pr.base.ref === 'main' && pr.head.repo.full_name === repository, 'Unexpected release PR');
    branch = pr.head.ref;
    const match = /^release\/update-(source|binary)-to-(\d+\.\d+\.\d+)$/.exec(branch);
    requireThat(match && pr.title === `chore: release ${match[2]}` && !pr.draft, 'Title, draft state and release branch must agree');
    [, variant, version] = match;
    sha = pr.head.sha;
    target = mode === 'publish' ? pr.merge_commit_sha : sha;
    requireThat(mode !== 'publish' || pr.merged, 'PR was not merged');
    const otherKind = variant === 'binary' ? 'source' : 'binary';
    const siblings = await get(`pulls?state=open&base=main&head=privy-io:release/update-${otherKind}-to-${version}`);
    requireThat(siblings.every(other => variant === 'source' && other.draft && other.title === `chore: binary fallback for ${version}`),
      'A competing candidate is still open');
  }
  requireThat(shaPattern.test(sha) && shaPattern.test(target), 'Invalid release commit');
  const candidate = await get(`commits/${sha}`);
  requireThat(candidate.author?.login === publisher && candidate.commit.verification.verified && candidate.parents.length === 1,
    'Expected a signed release candidate from the publisher');
  if (dispatched) {
    const ref = await get(`git/ref/heads/${branch}`);
    requireThat(ref.object.sha === sha, 'Tag-only candidate branch moved');
    if (version.includes('-')) {
      requireThat(variant === (version.includes('-rc.') ? 'source' : 'binary'), 'Wrong prerelease format');
    } else {
      // A tag-only stable release is a hotfix. It may never take the place of a stable PR.
      const [major, minor, patch] = version.split('.');
      requireThat(Number(patch) > 0, 'A tag-only stable release must have a previous patch');
      const prev = await get(`commits/${major}.${minor}.${Number(patch) - 1}`);
      requireThat(candidate.parents[0].sha === prev.sha, 'Hotfix is not based on its previous public patch');
      const previousTree = await get(`git/trees/${prev.commit.tree.sha}`);
      requireThat(previousTree.tree.some(({path}) => path === (variant === 'source' ? 'PrivySDK' : 'PrivySDK.xcframework')),
        'Hotfix changed distribution format');
    }
  } else if (mode === 'publish') {
    const merged = await get(`commits/${target}`);
    requireThat(merged.parents.length === 1 && merged.parents[0].sha === candidate.parents[0].sha &&
      merged.commit.tree.sha === candidate.commit.tree.sha, 'Squash did not preserve the reviewed tree and base');
  } else {
    const main = await get('git/ref/heads/main');
    requireThat(main.object.sha === candidate.parents[0].sha, 'Candidate is stale relative to main');
    requireThat(!await get(`git/ref/tags/${version}`, {optional:true}), 'Version is already tagged');
  }
  const path = variant === 'source' ? 'PrivySDK/Core/Internal/PrivyInternal.swift' : 'PrivySDK.podspec';
  const file = await get(`contents/${path}?ref=${target}`);
  const content = Buffer.from(file.content, 'base64').toString();
  const value = variant === 'source' ? /^    internal static let current = "([^"]+)"$/m : /^\s*s\.version\s*=\s*'([^']+)'\s*$/m;
  requireThat(value.exec(content)?.[1] === version, 'Embedded SDK version does not match the requested tag');
  if (variant === 'binary') requireThat(/^\s*s\.source\s*=.*:tag\s*=>\s*'([^']+)'/m.exec(content)?.[1] === version, 'Podspec source tag differs');
  return { version, target };
}

export async function ensureTag(version, target, get = api) {
  let ref = await get(`git/ref/tags/${version}`, {optional:true});
  if (!ref) {
    try {
      await get('git/refs', {body:{ref:`refs/tags/${version}`,sha:target}});
    } catch (error) {
      // Another delivery may have created the tag. Only its exact target can make that safe.
      if (!await get(`git/ref/tags/${version}`, {optional:true})) throw error;
    }
    ref = await get(`git/ref/tags/${version}`);
  }
  let object = ref.object;
  while (object.type === 'tag') object = (await get(`git/tags/${object.sha}`)).object;
  requireThat(object.type === 'commit' && object.sha === target, 'An existing tag points to a different commit; refusing to publish');
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const mode = process.argv[2];
  requireThat(['check','publish','tag-only'].includes(mode), 'Unknown release mode');
  const event = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8'));
  const { version, target } = await validate({event,mode});
  if (mode !== 'check') {
    await ensureTag(version, target);
    if (!await api(`releases/tags/${version}`, {optional:true})) {
      execFileSync('gh', ['release', 'create', version, '--repo', repository, '--verify-tag', '--title', version,
        '--notes', `See the [Privy iOS SDK ${version} changelog](https://docs.privy.io/basics/swift/changelog#${version.replaceAll('.', '-')}) for release details.`,
        ...(mode === 'tag-only' ? ['--latest=false'] : []), ...(!stable.test(version) ? ['--prerelease'] : [])], {stdio:'inherit'});
    }
  }
}
