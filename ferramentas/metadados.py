import json
import os
import sys
import time
import urllib.error
import urllib.request

T = os.environ['GH_TOKEN']


def pedir(url, dados=None):
    for i in range(5):
        r = urllib.request.Request(url, data=json.dumps(dados).encode() if dados else None, headers={'Authorization': 'Bearer ' + T, 'Accept': 'application/vnd.github+json', 'User-Agent': 'laboratorio'})
        try:
            with urllib.request.urlopen(r, timeout=60) as x:
                return json.load(x)
        except urllib.error.HTTPError as e:
            if e.code in (403, 429, 502, 503):
                time.sleep(20 * (i + 1))
                continue
            return {'erro': e.code}
        except Exception as e:
            time.sleep(5)
    return {'erro': 'sem resposta'}


Q = '''query($o:String!,$n:String!){repository(owner:$o,name:$n){nameWithOwner description stargazerCount forkCount createdAt pushedAt isArchived isFork licenseInfo{spdxId} primaryLanguage{name}
 watchers{totalCount} abertas:issues(states:OPEN){totalCount} fechadas:issues(states:CLOSED){totalCount} prAbertos:pullRequests(states:OPEN){totalCount} prAceitos:pullRequests(states:MERGED){totalCount} prRecusados:pullRequests(states:CLOSED){totalCount}
 releases(first:5,orderBy:{field:CREATED_AT,direction:DESC}){totalCount nodes{tagName publishedAt isPrerelease releaseAssets(first:30){nodes{name size downloadCount}}}}
 maisComentadas:issues(first:40,orderBy:{field:COMMENTS,direction:DESC}){nodes{number title state createdAt closedAt comments{totalCount} labels(first:6){nodes{name}} url}}
 recentes:issues(first:60,orderBy:{field:CREATED_AT,direction:DESC}){nodes{number title state createdAt comments{totalCount} labels(first:6){nodes{name}} url}}
 }}'''
saida = {'coletado_em': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'projetos': {}}
for l in open(sys.argv[1]):
    l = l.strip()
    if not l:
        continue
    o, n = l.split('/')
    j = pedir('https://api.github.com/graphql', {'query': Q, 'variables': {'o': o, 'n': n}})
    d = (j.get('data') or {}).get('repository') if isinstance(j, dict) else None
    saida['projetos'][l] = d or {'erro': j}
    print(l, 'ok' if d else str(j)[:200])
    time.sleep(0.6)
json.dump(saida, open(sys.argv[2], 'w'), ensure_ascii=False, indent=1)
