"""Turn the captured output into the demo's event list (events.json in the current folder).
Usage: python3 events.py <work-dir-from-capture.sh>"""
import json, sys
S = sys.argv[1].rstrip('/')
inst = open(S + '/out-install.txt').read().replace(S + '/code/my-app', '~/code/my-app').rstrip('\n').split('\n')
stop = json.load(open(S + '/out-stop1.json'))['reason']
start = json.load(open(S + '/out-start.json'))['systemMessage']
prog = open(S + '/phone/PROGRESS.md').read().rstrip('\n').split('\n')
E = []
def cap(t): E.append({'caption': t, 'hold': 300})
def L(kind, text, hold=120, typed=False): E.append({'pane': 'L', 'kind': kind, 'text': text, 'hold': hold, 'typed': typed})
def R(kind, text, hold=120, typed=False): E.append({'pane': 'R', 'kind': kind, 'text': text, 'hold': hold, 'typed': typed})
cap('1 · Install in your repo with one command')
L('cmd', 'curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash', 300, True)
for i, l in enumerate(inst): L('out', l, 60 if i < len(inst) - 5 else 150)
E[-1]['hold'] = 1800
L('cmd', 'git add -A && git commit -m "Add Continuum" && git push', 1200, True)
cap('2 · Work with Claude. Before it finishes, the Stop hook asks for a handoff')
L('sep', '── Claude Code on the laptop ──', 400)
L('user', '> Build the login page', 900, True)
L('claude', '● Wrote login.js and updated PROGRESS.md', 1000)
L('hook', 'Stop hook ▸ ' + stop, 4500)
L('claude', '● Handoff: docs/log/2026-12-05-login-page.md, PROGRESS.md', 700)
L('claude', '● git commit -m "Login page; session handoff" && git push', 900)
L('hook', 'Stop hook ▸ (nothing left to sync: Claude may stop)', 2200)
cap('3 · Open the phone: the start hook pulls, Claude knows where you stopped')
R('sep', '── Claude Code on the phone (cloud) ──', 500)
R('hook', 'SessionStart hook ▸ ' + start, 1800)
R('user', '> Where did we stop?', 800, True)
R('claude', '● Reading PROGRESS.md', 600)
for l in prog: R('out', l, 90)
E[-1]['hold'] = 4500
json.dump(E, open('events.json', 'w'), indent=1)
