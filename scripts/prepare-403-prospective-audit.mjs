import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const repo = 'crgasparoto-br/training-system';
const historicalBase = '83fb8695eed0a7e74f506da01b9dfe2560cc11dc';
const historicalHead = '00c8776a0c0a4a56f15b9700c0e47f983fe49453';
const historicalMerge = '2e040323c576d9d066d00c83b75cf3368c8ebee5';
const github = 'https://github.com/' + repo;
const isSha = (value) => typeof value === 'string' && /^[0-9a-f]{40}$/.test(value);

function checkPr(pr, number, merged) {
  if (!pr || pr.repo !== repo || pr.baseRepo !== repo || pr.number !== number ||
    pr.merged !== merged || ![pr.base, pr.head, pr.merge].every(isSha) ||
    pr.base === pr.head) {
    throw new Error('unexpected pull request identity: #' + number);
  }
}

function checkRun(run, head, prNumber) {
  if (!run || run.repo !== repo || !Number.isSafeInteger(run.id) || run.id <= 0 ||
    run.head !== head || run.event !== 'pull_request' || run.status !== 'completed' ||
    run.conclusion !== 'success' || !Array.isArray(run.number) ||
    (run.number.length > 0 && (run.number.length !== 1 || run.number[0] !== prNumber))) {
    throw new Error('unexpected CI identity or result: #' + prNumber);
  }
  return run.number.includes(prNumber) ? 'listed-in-run' : 'association-not-listed';
}

/** Prepares review inputs, never verifies source authenticity or satisfies an audit gate. */
export function prepareRequest(input) {
  const { historical, current, preview, historicalCi, currentCi } = input ?? {};
  checkPr(historical, 539, true);
  if (historical.base !== historicalBase || historical.head !== historicalHead ||
    historical.merge !== historicalMerge) throw new Error('unexpected historical material: #539');
  checkPr(current, 598, false);
  if (!preview || preview.sha !== current.merge || !Array.isArray(preview.parents) ||
    preview.parents.length !== 2 || preview.parents[0] !== current.base ||
    preview.parents[1] !== current.head) throw new Error('unexpected merge preview for #598');
  const historicalBinding = checkRun(historicalCi, historical.head, 539);
  const currentBinding = checkRun(currentCi, current.head, 598);
  if (currentBinding !== 'listed-in-run') throw new Error('CI does not identify PR #598');
  return {
    schema_version: 1, purpose: 'prospective-audit-intake-only', requirement: 'REQ-007/S-007',
    original_review_manifest: 'not-recovered',
    merge_authorized_by_this_record: false, requirement_closed: false,
    historical: {
      pr: 539, url: github + '/pull/539', base: historical.base, head: historical.head,
      merge: historical.merge, ci: github + '/actions/runs/' + historicalCi.id,
      ci_pr_association: historicalBinding,
    },
    current: {
      pr: 598, url: github + '/pull/598', base: current.base, head: current.head,
      preview: preview.sha, ci: github + '/actions/runs/' + currentCi.id,
    },
    pending: [
      ...(historicalBinding === 'association-not-listed' ? ['independently-bind-historical-ci-to-pr'] : []),
      'authenticate-original-sources-and-evidence',
      'record-independent-review-and-preserve-known-history-and-unknowns',
      'verify-versioned-governance-rule-on-applicable-trusted-anchor',
      'apply-existing-audit-and-merge-gates',
    ],
  };
}

if (process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url) {
  try {
    if (process.argv.length !== 3) throw new Error('usage: node scripts/prepare-403-prospective-audit.mjs <observed.json>');
    const source = readFileSync(process.argv[2]);
    const report = prepareRequest(JSON.parse(source.toString('utf8')));
    report.input_sha256 = createHash('sha256').update(source).digest('hex');
    process.stdout.write(JSON.stringify(report, null, 2) + '\n');
  } catch (error) {
    console.error('prospective audit intake: ' + error.message);
    process.exitCode = 1;
  }
}
