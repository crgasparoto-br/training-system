import assert from 'node:assert/strict';
import test from 'node:test';
import { prepareRequest } from './prepare-403-prospective-audit.mjs';

const repo = 'crgasparoto-br/training-system';
const b = 'b'.repeat(40), h = 'c'.repeat(40), v = 'd'.repeat(40);
function facts() {
  const historical = { repo, baseRepo: repo, number: 539, merged: true,
    base: '83fb8695eed0a7e74f506da01b9dfe2560cc11dc',
    head: '00c8776a0c0a4a56f15b9700c0e47f983fe49453',
    merge: '2e040323c576d9d066d00c83b75cf3368c8ebee5' };
  const current = { repo, baseRepo: repo, number: 598, merged: false, base: b, head: h, merge: v };
  const ci = { repo, status: 'completed', conclusion: 'success', event: 'pull_request' };
  return { historical, current, preview: { sha: v, parents: [b, h] },
    historicalCi: { ...ci, head: historical.head, id: 1, number: [] },
    currentCi: { ...ci, head: h, id: 2, number: [598] } };
}

test('preserves absence of the original and the unlisted historical association', () => {
  const result = prepareRequest(facts());
  assert.equal(result.historical.ci_pr_association, 'association-not-listed');
  assert.equal(result.original_review_manifest, 'not-recovered');
  assert.equal(result.requirement_closed, false);
  assert.equal(result.merge_authorized_by_this_record, false);
  assert(result.pending.includes('independently-bind-historical-ci-to-pr'));
});

test('even positively linked inputs do not close a gate', () => {
  const input = facts();
  input.historicalCi.number = [539];
  input.requirement_closed = true;
  input.merge_authorized_by_this_record = true;
  const result = prepareRequest(input);
  assert.equal(result.historical.ci_pr_association, 'listed-in-run');
  assert.equal(result.requirement_closed, false);
  assert.equal(result.merge_authorized_by_this_record, false);
  assert(result.pending.includes('verify-versioned-governance-rule-on-applicable-trusted-anchor'));
});

for (const [name, mutate] of [
  ['wrong historical HEAD', (x) => { x.historical.head = h; }],
  ['reversed preview parents', (x) => { x.preview.parents.reverse(); }],
  ['CI for a different candidate', (x) => { x.currentCi.head = b; }],
  ['CI not linked to PR #598', (x) => { x.currentCi.number = []; }],
  ['historical CI links to a different PR', (x) => { x.historicalCi.number = [598]; }],
  ['CI associated with more than one PR', (x) => { x.currentCi.number = [598, 599]; }],
  ['unfinished CI', (x) => { x.currentCi.status = 'in_progress'; }],
  ['wrong current repository', (x) => { x.current.baseRepo = 'example/other'; }],
]) {
  test('refuses ' + name, () => {
    const input = facts();
    mutate(input);
    assert.throws(() => prepareRequest(input));
  });
}
