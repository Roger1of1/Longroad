#!/usr/bin/env python3
"""Reads what run.sh's test processes wrote and says what is new.

One process per test target, each with its log (<target>.log) and Swift Testing's own results by test
(<target>-swift-testing.xml). A failure is taken for nothing new only if known-gaps.txt names the test; a gap that passes is
reported, so that the list stays true; a process that ended without its results crashed, and the last test it had begun is named.

Usage: judge.py <folder with the logs> <known-gaps.txt> <what was asked for> ...
       what was asked for: run.sh's own arguments, <target>[.<suite>[/<function>]]; one that no test answers to is reported.
Exit status 1 when anything needs a look.
"""
import os
import re
import sys
import xml.etree.ElementTree as ElementTree


def gaps(path):
    """{test: reason} from the list; a line without a reason stops the run."""
    found = {}
    for number, line in enumerate(open(path, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        name, _, reason = line.partition('   ')
        if not reason.strip():
            sys.exit('%s:%d: give the test, three spaces and the reason' % (os.path.basename(path), number))
        found[name.strip()] = reason.strip()
    return found


def results(path):
    """{test: [message of each failure]} of one target."""
    outcome = {}
    for case in ElementTree.parse(path).iter('testcase'):
        name = '%s/%s' % (case.get('classname'), case.get('name'))
        outcome.setdefault(name, []).extend(f.get('message') or '' for f in case.findall('failure'))
    return outcome


def short(message, limit=300):
    message = ' '.join(message.split())
    return message if len(message) <= limit else message[:limit] + ' …'


def main():
    folder, listed, asked = sys.argv[1], gaps(sys.argv[2]), sys.argv[3:]
    targets = list(dict.fromkeys(name.split('.', 1)[0] for name in asked))
    news = 0
    total = {'ran': 0, 'gaps': 0}
    for target in targets:
        log = os.path.join(folder, target + '.log')
        xml = os.path.join(folder, target + '-swift-testing.xml')
        if not os.path.exists(xml):
            text = open(log, encoding='utf-8', errors='replace').read() if os.path.exists(log) else ''
            begun = re.findall(r'^◇ Test (.*) started\.$', text, flags=re.M)
            last = [line for line in text.strip().split('\n') if line][-1:] or ['(no output)']
            print('CRASH %s: no results. The last test it had begun: %s' % (target, begun[-1] if begun else '(none)'))
            print('      %s' % short(last[0]))
            news += 1
            continue
        outcome = results(xml)
        total['ran'] += len(outcome)
        for test in sorted(outcome):
            messages = outcome[test]
            if messages and test in listed:
                total['gaps'] += 1
            elif messages:
                news += 1
                print('FAIL  %s' % test)
                for message in messages[:3]:
                    print('      %s' % short(message))
            elif test in listed:
                news += 1
                print('GAP CLOSED  %s passes: take its line out of known-gaps.txt (%s)' % (test, listed[test]))
        for name in asked:
            if name.split('.', 1)[0] == target and not any(test.startswith(name) for test in outcome):
                news += 1
                print('NO TEST  %s: no test of that name ran' % name)
        for test in sorted(listed):
            if target in asked and test.startswith(target + '.') and test not in outcome:
                news += 1
                print('GAP GONE  %s did not run: renamed or removed? Mend known-gaps.txt' % test)
    print('app-tests: %d tests in %d targets, %d known gaps (known-gaps.txt), %s'
          % (total['ran'], len(targets), total['gaps'], 'nothing new' if not news else '%d to look at' % news))
    return 1 if news else 0


if __name__ == '__main__':
    sys.exit(main())
