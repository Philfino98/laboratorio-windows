import sys, json, os, collections, subprocess
sys.path.insert(0, '/home/claude/auditoria/ferramentas')
from comum import *
DADOS = '/home/claude/auditoria/dados'
SINAIS = {
    'baixa arquivo': r'(?i)(Invoke-WebRequest|\biwr\b|Invoke-RestMethod|\birm\b|DownloadFile|DownloadString|Start-BitsTransfer|bitsadmin|\bcurl(\.exe)?\b.*https?:|\bwget\b|HttpClient|GetAsync\(|GetStringAsync|WebClient)',
    'baixa e executa na hora': r'(?i)((iwr|irm|Invoke-WebRequest|Invoke-RestMethod|DownloadString|curl)[^\n]{0,200}\|\s*(iex|Invoke-Expression)|(iex|Invoke-Expression|\[scriptblock\]::Create)[^\n]{0,160}(iwr|irm|DownloadString|Invoke-WebRequest|Invoke-RestMethod))',
    'cria tarefa agendada': r'(?i)(schtasks[^\n]{0,40}/create|Register-ScheduledTask|RegisterTaskDefinition|TaskService)',
    'cria serviço ou driver': r'(?i)(\bsc(\.exe)?\s+create\b|New-Service\b|CreateService\()',
    'entra na inicialização (Run/RunOnce)': r'(?i)CurrentVersion\\\\?Run(Once)?["\'\s\\/]',
    'exclusão no Defender': r'(?i)(Add-MpPreference|Set-MpPreference)[^\n]{0,120}Exclusion|Windows Defender\\\\?Exclusions',
    'desliga o Defender': r'(?i)(DisableAntiSpyware|DisableRealtimeMonitoring|DisableAntiVirus|WinDefend[^\n]{0,60}(4|disabled)|TamperProtection)',
    'desliga o SmartScreen': r'(?i)(EnableSmartScreen|SmartScreenEnabled)',
    'desliga o UAC': r'(?i)(EnableLUA|ConsentPromptBehaviorAdmin)',
    'desliga o Firewall': r'(?i)(advfirewall\s+set\s+(allprofiles|currentprofile)\s+state\s+off|EnableFirewall|Set-NetFirewallProfile[^\n]*False)',
    'desliga mitigações da CPU': r'(?i)(FeatureSettingsOverride|DisableExceptionChainValidation|KernelSEHOPEnabled|MitigationOptions|Set-ProcessMitigation)',
    'desliga VBS/HVCI': r'(?i)(EnableVirtualizationBasedSecurity|HypervisorEnforcedCodeIntegrity|hypervisorlaunchtype)',
    'bloqueia Windows Update': r'(?i)(wuauserv|NoAutoUpdate|WaaSMedic|UsoSvc|TargetReleaseVersion)',
    'mexe no hosts': r'(?i)drivers\\\\?etc\\\\?hosts',
    'instala certificado': r'(?i)(certutil[^\n]{0,40}-addstore|Import-Certificate|Import-PfxCertificate)',
    'modo de teste/assinatura': r'(?i)(testsigning|nointegritychecks|loadoptions\s+DISABLE_INTEGRITY)',
    'executa como TrustedInstaller': r'(?i)(TrustedInstaller|NSudo|PowerRun|MinSudo|SuperUser64|nircmd)',
    'webhook ou telemetria própria': r'(?i)(discord(app)?\.com/api/webhooks|api\.telegram\.org|google-analytics|sentry\.io|posthog|appcenter|applicationinsights|amplitude|mixpanel|plausible\.io|aptabase|umami)',
    'apaga pontos de restauração': r'(?i)(vssadmin[^\n]{0,20}delete|DisableSR|Disable-ComputerRestore)',
    'código ofuscado': r'(?i)(-enc(odedcommand)?\s+[A-Za-z0-9+/=]{80,}|FromBase64String\([^\n]{120,}|\[char\]\d+\s*\+\s*\[char\]\d+)',
}
EXT = ('.ps1', '.psm1', '.psd1', '.bat', '.cmd', '.cs', '.rs', '.dart', '.ts', '.tsx', '.js', '.vbs', '.py', '.c', '.cpp', '.h', '.go', '.yml', '.yaml', '.json', '.reg', '.xaml', '.lua', '.nt', '.txt')
fora = r'(?i)(^|/)(tests?|pester|\.github|docs?|vendor|third_party|node_modules)/|\.Tests\.ps1$|package-lock|locali[sz]ation|/i18n/|/lang(uage)?s?/'
res = {}
for R in sorted(os.listdir(REPOS)):
    if not os.path.isdir(REPOS + '/' + R + '/.git'): continue
    r = {'sinais': collections.defaultdict(list), 'binarios': [], 'urls': collections.Counter()}
    for rel in arquivos(R):
        cam = REPOS + '/' + R + '/' + rel
        if re.search(r'(?i)\.(exe|dll|sys|msi|zip|7z|cab|msix|appx|nip|pow|jar)$', rel):
            try: r['binarios'].append([rel, os.path.getsize(cam)])
            except OSError: pass
            continue
        if not rel.lower().endswith(EXT) or re.search(fora, rel): continue
        try:
            if os.path.getsize(cam) > 6e6: continue
        except OSError: continue
        t = ler(cam)
        for n, p in SINAIS.items():
            for m in re.finditer(p, t):
                l = linha_de(t, m.start())
                v = r['sinais'][n]
                if len(v) < 400: v.append([rel, l, t.split('\n')[l - 1].strip()[:200]])
        for m in re.finditer(r'https?://([A-Za-z0-9.-]+)', t): r['urls'][m.group(1).lower()] += 1
    r['sinais'] = dict(r['sinais']); r['urls'] = dict(r['urls'].most_common(80))
    res[R] = r
json.dump(res, open(DADOS + '/ocultos.json', 'w'), ensure_ascii=False)
nomes = list(SINAIS)
print('projeto'.ljust(40), ' '.join('%2d' % (i + 1) for i in range(len(nomes))), 'bin')
for R, r in res.items(): print(R[:40].ljust(40), ' '.join('%2s' % (min(99, len(r['sinais'].get(n, []))) or '.') for n in nomes), len(r['binarios']))
for i, n in enumerate(nomes): print(i + 1, n)
