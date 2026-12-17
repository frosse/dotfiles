"""Runs inside a wm-task sandbox as guest root (wm-task pipes it to python3).

Installs the agent's status hooks as system-level (managed) configuration, so
the sandbox's own user settings stay untouched and Codex needs no hook trust.
Each hook appends one word to ~/.local/state/wm-task/status, which the host's
wm-task-status bridge reads. Safe to run on every launch.

Usage: python3 - claude|codex
"""
import json,os,sys

HOOK='/usr/local/bin/wm-task-status-hook'
SCRIPT='''#!/bin/sh
# Installed by the host's wm-task. Records the agent's state for the host's
# status bridge, which accepts only the words below.
cat >/dev/null 2>&1
case "$1" in working|waiting|done|clear) ;; *) exit 0 ;; esac
d="$HOME/.local/state/wm-task" f="$HOME/.local/state/wm-task/status"
mkdir -p "$d" 2>/dev/null || exit 0
# Append: the bridge follows this file, and a short append is atomic.
[ "$(wc -c <"$f" 2>/dev/null || echo 0)" -lt 65536 ] || : >"$f"
printf '%s\\n' "$1" >>"$f"
exit 0
'''
# Same mapping as the host's workmux hooks; SessionStart clears, as
# workmux register-agent does.
EVENTS={
    'claude':[('SessionStart','startup|resume|clear|fork','clear'),('UserPromptSubmit',None,'working'),
              ('PostToolUse',None,'working'),('Notification','permission_prompt|elicitation_dialog','waiting'),
              ('Stop',None,'done')],
    'codex':[('SessionStart','startup|resume|clear','clear'),('UserPromptSubmit',None,'working'),
             ('PostToolUse',None,'working'),('SubagentStart',None,'working'),('SubagentStop',None,'working'),
             ('PermissionRequest',None,'waiting'),('Stop',None,'done')],
}
CONFIG={'claude':'/etc/claude-code/managed-settings.json','codex':'/etc/codex/hooks.json'}

def put(path,text,mode):
    os.makedirs(os.path.dirname(path),mode=0o755,exist_ok=True)
    tmp=path+'.wm-task.tmp'
    with open(tmp,'w') as f: f.write(text)
    os.chmod(tmp,mode)
    os.replace(tmp,path)

agent=sys.argv[1]
if agent not in EVENTS: raise SystemExit('agent must be claude or codex')
put(HOOK,SCRIPT,0o755)
path=CONFIG[agent]
try:
    with open(path) as f: doc=json.load(f)
except FileNotFoundError:
    doc={}
hooks=doc.setdefault('hooks',{})
for event in list(hooks):
    hooks[event]=[g for g in hooks[event] if not any(HOOK in h.get('command','') for h in g.get('hooks',[]))]
    if not hooks[event]: del hooks[event]
for event,matcher,word in EVENTS[agent]:
    group={'hooks':[{'type':'command','command':f'{HOOK} {word}'}]}
    if matcher: group['matcher']=matcher
    hooks.setdefault(event,[]).append(group)
put(path,json.dumps(doc,indent=2)+'\n',0o644)
