#!/usr/bin/env python3
"""Stub fidelity guard: no stub declares an API that sdk-absent.txt lists as missing from the iOS 26 SDK.

The stubs are hand-written, so they can accept code the real SDK rejects (the `addPresentedHandler` case of November 2026: the
Linux type-check passed and every iOS build on the Mac failed). This is the cheap half of keeping them honest: a list of names
the Mac has rejected, which must not come back. The thorough half is an interface comparison with swift-api-digester on the Mac
(README, "Keeping the stubs honest").

Usage: stub-guard.py [stub directory]   (default: stubs/ beside this file). Exit status 1 on a finding.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def entries(path):
    found = []
    for number, line in enumerate(open(path, encoding='utf-8'), 1):
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        parts = line.split(None, 2)
        if len(parts) < 3:
            sys.exit('%s:%d: give the type, the member and the evidence' % (os.path.basename(path), number))
        found.append((parts[0], parts[1], parts[2]))
    return found


def code_without_comments(text):
    # Block comments, then line comments; string literals in the stubs hold no `//`.
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    return '\n'.join(line.split('//', 1)[0] for line in text.split('\n'))


def main():
    stubs = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'stubs')
    absent = entries(os.path.join(HERE, 'sdk-absent.txt'))
    findings = 0
    for root, _, files in os.walk(stubs):
        for name in sorted(files):
            if not name.endswith('.swift'):
                continue
            path = os.path.join(root, name)
            lines = code_without_comments(open(path, encoding='utf-8').read()).split('\n')
            for type_name, member, evidence in absent:
                pattern = re.compile(r'\b%s\b' % re.escape(member))
                for number, line in enumerate(lines, 1):
                    if pattern.search(line):
                        findings += 1
                        print('%s:%d: the stubs must not declare %s.%s, which the iOS 26 SDK lacks (%s)'
                              % (os.path.relpath(path, HERE), number, type_name, member, evidence))
    print('stub-guard: %d finding(s); %d SDK-absent APIs listed in sdk-absent.txt' % (findings, len(absent)))
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
