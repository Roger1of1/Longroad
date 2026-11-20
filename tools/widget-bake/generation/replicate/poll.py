"""Pick up a prediction that a gen script stopped waiting for (its deadline passed): wait for it, then save its result,
outputs, ledger line and generations.jsonl line as the gen script would have.

    poll.py --work DIR --lane LANE NAME PREDICTION_ID     (LANE: bake, loops, loops2 or seq; W/clips/NAME.request.json must exist)

Free: only GET calls. Needs REPLICATE_API_TOKEN in the environment. Exit codes: 0 done, 1 the prediction failed or an input
is missing, 2 usage.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'lib'))
import workdir  # noqa: E402
import replicate  # noqa: E402

W = workdir.init(None)

if __name__ == '__main__':
    name, pid = workdir.positional(__doc__, 2, 2)
    workdir.need(os.path.join(W, 'clips', f'{name}.request.json'), f'the request record of {name}')
    replicate.finish(W, name, replicate.wait(pid, deadline=3 * 3600))
