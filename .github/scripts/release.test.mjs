import assert from 'node:assert/strict';
import { test } from 'node:test';
import { validate, ensureTag } from './release.mjs';

const repo = 'privy-io/privy-ios', bot = 'publisher-blobby[bot]', sha = 'a'.repeat(40), target = 'b'.repeat(40);
const version = '2.20.0';
const branch = 'release/update-source-to-2.20.0';
const stamp = v => ({content:Buffer.from(`    internal static let current = "${v}"\n`).toString('base64')});
const candidate = {author:{login:bot}, commit:{verification:{verified:true},tree:{sha:'tree'}}, parents:[{sha:'parent'}]};
const event = {pull_request:{head:{ref:branch,sha,repo:{full_name:repo}},base:{ref:'main'},user:{login:bot},
  title:`chore: release ${version}`,draft:false,merged:true,merge_commit_sha:target}};
function api(overrides = {}) {
  const paths = {
    [`pulls?state=open&base=main&head=privy-io:release/update-binary-to-${version}`]:
      [{draft:true,title:`chore: binary fallback for ${version}`}],
    [`commits/${sha}`]:candidate, [`commits/${target}`]:candidate,
    'git/ref/heads/main':{object:{sha:'parent'}}, [`git/ref/tags/${version}`]:null,
    [`contents/PrivySDK/Core/Internal/PrivyInternal.swift?ref=${target}`]:stamp(version),
    [`contents/PrivySDK/Core/Internal/PrivyInternal.swift?ref=${sha}`]:stamp(version),
    ...overrides,
  };
  return async path => {assert.ok(Object.hasOwn(paths,path),path);return paths[path];};
}

test('published version must match the reviewed PR, merge tree, base and embedded version', async () => {
  assert.deepEqual(await validate({event,mode:'check'},api()), {version,target:sha});
  assert.deepEqual(await validate({event,mode:'publish'},api()), {version,target});
  await assert.rejects(validate({event,mode:'publish'},api({[`commits/${target}`]:{...candidate,parents:[{sha:'new-main'}]}})),/Squash/);
  await assert.rejects(validate({event,mode:'publish'},api({[`contents/PrivySDK/Core/Internal/PrivyInternal.swift?ref=${target}`]:stamp('2.19.1')})),/Embedded/);
  await assert.rejects(validate({event,mode:'check'},api({[`pulls?state=open&base=main&head=privy-io:release/update-binary-to-${version}`]:
    [{draft:false,title:`chore: release ${version}`}]})),/competing/);
  await assert.rejects(validate({event:{pull_request:{...event.pull_request,title:'chore: release 2.20.1'}},mode:'check'},api()),/Title/);
});

test('resume only a tag that peels to the selected commit', async () => {
  const ref = `git/ref/tags/${version}`;
  await assert.rejects(ensureTag(version,target,api({[ref]:{object:{type:'commit',sha}}})),/different commit/);
  await ensureTag(version,target,api({[ref]:{object:{type:'tag',sha}},[`git/tags/${sha}`]:{object:{type:'commit',sha:target}}}));
  let saved;
  await ensureTag(version,target,async (path,opts) => {
    if (path === 'git/refs') {saved=opts.body;return {};}
    assert.equal(path,ref);
    return saved ? {object:{type:'commit',sha:saved.sha}} : null;
  });
  assert.deepEqual(saved,{ref:`refs/tags/${version}`,sha:target});
});

test('tag-only publication requires the publisher, verified staging ref and correct channel', async () => {
  const rc = '2.20.0-rc.1';
  const dispatch = {sender:{login:bot},client_payload:{sha,version:rc,variant:'source'}};
  const get = api({[`git/ref/heads/release/tag-source-${rc}`]:{object:{sha}},[`contents/PrivySDK/Core/Internal/PrivyInternal.swift?ref=${sha}`]:stamp(rc)});
  assert.deepEqual(await validate({event:dispatch,mode:'tag-only'},get),{version:rc,target:sha});
  await assert.rejects(validate({event:{...dispatch,sender:{login:'other'}},mode:'tag-only'},get),/sender/);
  await assert.rejects(validate({event:dispatch,mode:'tag-only'},api({[`git/ref/heads/release/tag-source-${rc}`]:{object:{sha:target}}})),/moved/);
});
