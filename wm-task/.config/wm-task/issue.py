"""Executed by sbx on the HOST. Only stdout goes to its credential proxy."""
import base64, json, os, stat, subprocess, sys, time, urllib.request
from pathlib import Path

config = Path.home()/'.config/wm-task'
def encode(value):
    return base64.urlsafe_b64encode(value).rstrip(b'=')

def issue(project, setup=None):
    project_config = json.loads((config/'projects.json').read_text())[project]
    app = setup or json.loads((config/'app.json').read_text())
    key = config/'app.pem'
    mode = key.lstat()
    if not stat.S_ISREG(mode.st_mode) or mode.st_uid != os.getuid() or mode.st_mode & 0o077:
        raise ValueError('app.pem must be a private file owned by you (chmod 600)')
    rid, permission = project_config['id'], project_config['contents']
    if type(rid) is not int or rid <= 0 or permission not in ('read','write'):
        raise ValueError('invalid project scope')
    now = int(time.time())
    claims = dict(iat=now-60, exp=now+480, iss=str(int(app['app_id'])))
    data = encode(b'{"alg":"RS256","typ":"JWT"}') + b'.' + encode(json.dumps(claims).encode())
    sig = subprocess.check_output(['/opt/homebrew/bin/openssl','dgst','-sha256','-sign',str(key)],input=data)
    jwt = (data+b'.'+encode(sig)).decode()
    client = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect)
    if setup:
        req=urllib.request.Request('https://api.github.com/repos/'+project_config['repo']+'/installation',
            headers={'Authorization':'Bearer '+jwt,'User-Agent':'wm-task-host'})
        with client.open(req,timeout=12) as res:
            installation=json.load(res)
        if installation['repository_selection']!='selected' or installation.get('suspended_at'):
            raise ValueError('Install the app on selected repositories and ensure it is active')
        app['installation_id']=int(installation['id'])
    url = 'https://api.github.com/app/installations/%d/access_tokens' % int(app['installation_id'])
    body = json.dumps(dict(repository_ids=[rid],permissions={'contents':permission})).encode()
    request = urllib.request.Request(url, body, {'Authorization':'Bearer '+jwt,
        'Accept':'application/vnd.github+json','User-Agent':'wm-task-host'})
    # Never follow a redirect with the bearer header.
    with client.open(request,timeout=12) as res:
        reply = json.load(res)
    perms = reply['permissions']
    if ([r['id'] for r in reply['repositories']] != [rid] or
        reply['repositories'][0]['full_name'].lower()!=project_config['repo'].lower() or
        perms.get('contents')!=permission or perms.get('metadata','read')!='read' or
        set(perms)-{'metadata','contents'}):
        raise ValueError('unexpected GitHub grant')
    return reply['token']

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args):
        return None

if __name__ == '__main__':
    if sys.argv[1]=='setup':
        os.umask(0o077)
        project=str(Path.cwd())
        app={'app_id':int(sys.argv[2])}
        token=issue(project,app)
        repo=json.loads((config/'projects.json').read_text())[project]
        headers={'Authorization':'Bearer '+token,'User-Agent':'wm-task-host'}
        request=urllib.request.Request('https://api.github.com/installation/repositories',headers=headers)
        with urllib.request.build_opener(NoRedirect).open(request,timeout=12) as res:
            grant=json.load(res)
        if grant['total_count']!=1 or grant['repositories'][0]['id']!=repo['id']:
            sys.exit('Unexpected repository scope')
        (config/'app.json').write_text(json.dumps(app))
        print('Verified one repository:',repo['repo'],repo['contents'])
    else:
        print(issue(sys.argv[1]))
