"""Collect immutable Lab5 evidence without turning rule exclusions into signoff."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from collect_lab5 import checks, lvs


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def collect(run):
    manifest = json.loads((run / 'manifest.json').read_text())
    for source, digest in manifest['input_sha256'].items():
        assert sha(run / 'inputs' / Path(source).name) == digest, source
    stages = {}
    for name in ('v2lvs', 'streamin_exact', 'build_layout', 'pre_streamout',
                 'drc_pre', 'dummy_metal', 'dummy_od_po', 'merge', 'init_final',
                 'final_streamin', 'lvs_strict', 'lvs_teaching', 'drc_post', 'antenna', 'wb'):
        record = json.loads((run / 'logs' / (name + '.json')).read_text())
        assert not record['changed_during_run'], name
        for path, digest in record['output_sha256'].items():
            assert sha(path) == digest, path
        stages[name] = record['command_completed']
    drc = checks(run / 'drc_post/summary.rpt')
    exclusions = ('DRM', 'ESD', 'MOM', 'LUP')
    remaining = [row for row in drc['nonzero'] if not row['rule'].startswith(exclusions)]
    drc.update(course_exclusions=list(exclusions), remaining_after_course_exclusions=remaining,
               course_passed=not remaining)
    teaching = lvs(run / 'lvs/report.rpt')
    strict = lvs(run / 'lvs_strict/report.rpt')
    strict['io_pr_property_errors'] = len(re.findall(
        r'^\s*\d+\s+\S+\([0-9.,]+\)\s+R\(PR\)\s+',
        (run / 'lvs_strict/report.rpt').read_text(), re.M))
    antenna = checks(run / 'antenna/summary.rpt')
    wb = checks(run / 'wb/summary.rpt')
    erc = checks(run / 'lvs/erc.summary', erc=True)
    return dict(run=str(run), source_pnr_run=manifest['source_pnr_run'],
                input_sha256=manifest['input_sha256'], stage_commands_completed=stages,
                drc=drc, teaching_lvs=teaching, strict_lvs=strict, erc=erc,
                antenna=antenna, wire_bond=wb,
                course_checks_except_erc_review_passed=(all(stages.values()) and not remaining
                    and teaching['correct'] and antenna['expanded_results'] == 0
                    and wb['expanded_results'] == 0),
                foundry_signoff_passed=False,
                limitations=['Course DRC exclusions and teaching resistor tolerance remain explicit.',
                             'Strict IO resistor properties and ERC findings require review.',
                             'No postDummy PEX/STA, qualified RCmin/RCmax or EM/IR signoff.'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--run', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    result = collect(args.run.resolve())
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({key: result[key] for key in ('course_checks_except_erc_review_passed',
                                                   'foundry_signoff_passed')}))
