import json, glob, os, sys, math, collections, statistics as st
import numpy as np
from scipy import stats
D = '/home/claude/auditoria/dados/nuvem/testes/'
METRICAS = collections.OrderedDict([
    ('ram_mb', ('RAM em uso', 'MB', -1, lambda m: m['repouso'].get('ram_uso_mb'))),
    ('commit_mb', ('Memória comprometida', 'MB', -1, lambda m: m['repouso'].get('commit_mb'))),
    ('processos', ('Processos', '', -1, lambda m: m['repouso'].get('processos'))),
    ('threads', ('Threads', '', -1, lambda m: m['repouso'].get('threads'))),
    ('cpu_pct', ('CPU em repouso', '%', -1, lambda m: m['repouso'].get('cpu_pct'))),
    ('trocas', ('Trocas de contexto por segundo', '', -1, lambda m: m['repouso'].get('trocas_contexto_s'))),
    ('explorer_s', ('Área de trabalho pronta', 's', -1, lambda m: m.get('explorer_s'))),
    ('cpu_boot_s', ('CPU gasta até 5 min', 's', -1, lambda m: m.get('cpu_host_ate_medir_s'))),
    ('leitura_boot_mb', ('Disco lido até 5 min', 'MB', -1, lambda m: (m.get('disco_ate_medir') or {}).get('rd_bytes', None) and m['disco_ate_medir']['rd_bytes'] / 1e6)),
    ('escrita_boot_mb', ('Disco escrito até 5 min', 'MB', -1, lambda m: (m.get('disco_ate_medir') or {}).get('wr_bytes', None) and m['disco_ate_medir']['wr_bytes'] / 1e6)),
    ('boot_total_s', ('Inicialização completa (evento 100)', 's', -1, lambda m: boot(m, 'BootTime'))),
    ('boot_principal_s', ('Inicialização até a área de trabalho (evento 100)', 's', -1, lambda m: boot(m, 'MainPathBootTime'))),
    ('desligar_s', ('Tempo para desligar', 's', -1, lambda m: m.get('desligar_s'))),
    ('servicos', ('Serviços em execução', '', -1, lambda m: (m.get('estado') or {}).get('servicos_ativos'))),
    ('disco_gb', ('Disco usado', 'GB', -1, lambda m: (m.get('estado') or {}).get('disco_usado_gb'))),
    ('livre_fps', ('Quadros sintéticos, PC livre', 'fps', 1, lambda m: c(m, 'livre_fps_medio'))),
    ('livre_1pc', ('1% pior, PC livre', 'fps', 1, lambda m: c(m, 'livre_fps_1pc'))),
    ('livre_01pc', ('0,1% pior, PC livre', 'fps', 1, lambda m: c(m, 'livre_fps_01pc'))),
    ('carga_fps', ('Quadros sintéticos, CPU ocupada', 'fps', 1, lambda m: c(m, 'carga_fps_medio'))),
    ('carga_1pc', ('1% pior, CPU ocupada', 'fps', 1, lambda m: c(m, 'carga_fps_1pc'))),
    ('carga_01pc', ('0,1% pior, CPU ocupada', 'fps', 1, lambda m: c(m, 'carga_fps_01pc'))),
    ('carga_mmcss_fps', ('Quadros com MMCSS, CPU ocupada', 'fps', 1, lambda m: c(m, 'carga_mmcss_fps_medio'))),
    ('carga_mmcss_1pc', ('1% pior com MMCSS, CPU ocupada', 'fps', 1, lambda m: c(m, 'carga_mmcss_fps_1pc'))),
    ('sleep1', ('Sleep(1) com temporizador em 1 ms', 'ms', -1, lambda m: c(m, 'sleep1_1ms_ms_media'))),
    ('troca_us', ('Troca de thread', 'µs', -1, lambda m: c(m, 'troca_thread_us_p50'))),
    ('processo_ms', ('Abrir um processo', 'ms', -1, lambda m: c(m, 'abrir_processo_ms_p50'))),
    ('arquivos_ms', ('Criar 2.000 arquivos', 'ms', -1, lambda m: c(m, 'criar_2000_arquivos_ms'))),
    ('mem_ns', ('Latência da memória', 'ns', -1, lambda m: c(m, 'memoria_latencia_ns'))),
    ('mem_gbs', ('Cópia de memória', 'GB/s', 1, lambda m: c(m, 'memoria_copia_gbs'))),
    ('udp_rtt', ('Ida e volta UDP', 'µs', -1, lambda m: c(m, 'udp_rtt_us_p50'))),
    ('jitter', ('Variação da rede (jitter)', 'µs', -1, lambda m: c(m, 'udp_jitter_us'))),
    ('perda', ('Pacotes UDP perdidos', '', -1, lambda m: c(m, 'udp_perdidos'))),
    ('tcp_rtt', ('Ida e volta TCP', 'µs', -1, lambda m: c(m, 'tcp_rtt_us_p50'))),
    ('nagle_ms', ('Duas escritas TCP (Nagle)', 'ms', -1, lambda m: c(m, 'tcp_duas_escritas_nagle_ms_p50'))),
    ('ack_ms', ('Confirmação TCP atrasada', 'ms', -1, lambda m: c(m, 'tcp_ack_atrasado_ms_p50'))),
    ('tcp_down', ('Download TCP', 'Mbit/s', 1, lambda m: c(m, 'tcp_download_mbps'))),
    ('tcp_down_mmcss', ('Download TCP com som tocando', 'Mbit/s', 1, lambda m: c(m, 'tcp_download_com_mmcss_mbps'))),
    ('tcp_up', ('Upload TCP', 'Mbit/s', 1, lambda m: c(m, 'tcp_upload_mbps'))),
    ('zip1', ('7-Zip, 1 thread', 'MIPS', 1, lambda m: (m.get('7zip_mt1') or {}).get('total_mips'))),
    ('zip4', ('7-Zip, 4 threads', 'MIPS', 1, lambda m: (m.get('7zip_mt4') or {}).get('total_mips'))),
    ('d4kr', ('Disco 4K leitura', 'MiB/s', 1, lambda m: (m.get('disco_4k_leitura_q1') or {}).get('mibs'))),
    ('d4kw', ('Disco 4K escrita', 'MiB/s', 1, lambda m: (m.get('disco_4k_escrita_q1') or {}).get('mibs'))),
    ('dseqr', ('Disco sequencial, leitura', 'MiB/s', 1, lambda m: (m.get('disco_seq_leitura') or {}).get('mibs'))),
    ('pr_carregar', ('Carregar 4,5 GB com a memória cheia', 's', -1, lambda m: (m.get('pressao') or {}).get('carregar_s'))),
    ('pr_fps', ('Quadros com a memória cheia', 'fps', 1, lambda m: (m.get('pressao') or {}).get('fps_medio'))),
    ('pr_1pc', ('1% pior com a memória cheia', 'fps', 1, lambda m: (m.get('pressao') or {}).get('fps_1pc'))),
    ('pr_01pc', ('0,1% pior com a memória cheia', 'fps', 1, lambda m: (m.get('pressao') or {}).get('fps_01pc'))),
    ('pr_lentos', ('Quadros acima de 33 ms', '', -1, lambda m: (m.get('pressao') or {}).get('quadros_acima_33ms'))),
    ('pr_volta', ('Voltar aos programas de fundo', 'ms', -1, lambda m: (m.get('pressao') or {}).get('voltar_ao_fundo_ms'))),
    ('pr_livre', ('Memória livre antes do jogo', 'MB', 1, lambda m: (m.get('pressao') or {}).get('livre_com_fundo_mb'))),
    ('pr_lidas', ('Páginas lidas do disco no jogo', '', -1, lambda m: (m.get('pressao') or {}).get('jogo_paginas_lidas'))),
    ('dseqw', ('Disco sequencial, escrita', 'MiB/s', 1, lambda m: (m.get('disco_seq_escrita') or {}).get('mibs'))),
])


def boot(m, k):
    e = m.get('estado') or {}
    b = (e.get('boot') or [None])[0]
    if not b or not e.get('ligou') or b['quando'] < e['ligou']: return None
    return float(b[k]) / 1000


def c(m, k):
    v = (m.get('carga') or {}).get(k)
    return v if isinstance(v, (int, float)) else None


def carregar():
    tudo = {}
    for f in sorted(glob.glob(D + '*/resultado.json')):
        n = os.path.basename(os.path.dirname(f))
        r = json.load(open(f))
        t = collections.defaultdict(dict)
        for m in r['medidas']:
            if not isinstance(m.get('repouso'), dict): m['repouso'] = {}
            for k, (nome, un, s, fn) in METRICAS.items():
                try: v = fn(m)
                except Exception: v = None
                if isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v): t[(m['braco'], k)][m['rodada']] = float(v)
        tudo[n] = dict(res=r, t=t, bracos=[b['nome'] for b in r['plano']['bracos']])
    return tudo


def comparar(t, a, b, k):
    x, y = t.get((a, k), {}), t.get((b, k), {})
    r = sorted(set(x) & set(y))
    if len(r) < 3: return None
    X = np.array([x[i] for i in r]); Y = np.array([y[i] for i in r]); d = Y - X
    m = d.mean(); s = d.std(ddof=1); n = len(r)
    ep = s / math.sqrt(n)
    tc = stats.t.ppf(0.975, n - 1)
    p = 2 * stats.t.sf(abs(m / ep), n - 1) if ep > 0 else (0.0 if m else 1.0)
    base = X.mean()
    return dict(n=n, base=base, base_dp=X.std(ddof=1), trat=Y.mean(), trat_dp=Y.std(ddof=1), dif=m, dp_dif=s, ic=[m - tc * ep, m + tc * ep], p=float(p), pct=100 * m / base if base else None, ic_pct=[100 * (m - tc * ep) / base, 100 * (m + tc * ep) / base] if base else None)


AA = {('w11-controle', 'controle-b'), ('w10-controle', 'controle-b'), ('w11-desempenho', 'desempenho'), ('w10-desempenho', 'desempenho')}
AA |= {('w11-micro-cpu', b) for b in ('prio2A', 'prio26', 'mmcss10', 'mmcss0')} | {('w11-micro-rede', b) for b in ('nagle', 'limiterede')} | {('w11-micro-memoria', b) for b in ('svchost', 'visuais')}
AA |= {('w11-micro-fundo', 'widgets'), ('w11-micro-relogio', 'timerglobal'), ('w11-micro-relogio', 'prio18'), ('w11-micro-apps', 'paginacao')}
REFUTADAS = {('w10-perfil-desempenho', 'desempenho', 'tcp_down_mmcss'): 'não se repetiu em 12 inicializações (teste w10-perfil-rede)', ('w11-ajustes-cpu2', 'prio2A', 'carga_01pc'): 'não se repetiu em 12 inicializações (teste w11-prioridade)', ('w11-ajustes-rede2', 'nagle', 'udp_rtt'): 'não se repetiu em 10 inicializações (teste w11-rede-som)'}
FORA = {('w11-extremo', 'extremo'), ('w11-perfil-desempenho2', 'desempenho')}


def minha_selecao(plano): return '-dois' in plano or '-sojogos' in plano


def familia(plano): return plano[:3] + ('micro' if 'micro' in plano or 'ajustes' in plano else 'projeto')


if __name__ == '__main__':
    T = carregar(); saida = []
    for n, z in T.items():
        if z['res']['plano'].get('rodadas', 0) < 3: continue
        for b in z['bracos'][1:]:
            if (n, b) in FORA and (n != 'w11-extremo' or max(z['t'].get((b, 'ram_mb'), {0: 0})) < 5): continue
            for k in METRICAS:
                r = comparar(z['t'], z['bracos'][0], b, k)
                if r: saida.append(dict(plano=n, braco=b, metrica=k, nome=METRICAS[k][0], un=METRICAS[k][1], sentido=METRICAS[k][2], **r))
    for minha in (False, True):
        real = [x for x in saida if (x['plano'], x['braco']) not in AA and minha_selecao(x['plano']) == minha]
        o = sorted(range(len(real)), key=lambda i: real[i]['p']); m = len(o); q = [1.0] * m; ult = 1.0
        for pos in range(m, 0, -1):
            i = o[pos - 1]; ult = min(ult, real[i]['p'] * m / pos); q[i] = ult
        for x, v in zip(real, q): x['q'] = v
    aa = collections.defaultdict(list)
    for x in saida:
        if (x['plano'], x['braco']) in AA and x['pct'] is not None: aa[(familia(x['plano']), x['metrica'])].append(abs(x['pct']))
    for x in saida:
        x['aa'] = (x['plano'], x['braco']) in AA
        x['ruido_aa_pct'] = max(aa.get((familia(x['plano']), x['metrica'])) or aa.get((x['plano'][:3] + 'projeto', x['metrica'])) or [0])
        sig = x.get('q', x['p']) < 0.05
        forte = x['pct'] is not None and abs(x['pct']) > max(1.0, x['ruido_aa_pct'])
        x['conclusao'] = 'sem diferença comprovada' if not (sig and forte) else ('melhor' if x['dif'] * x['sentido'] > 0 else 'pior')
        ref = REFUTADAS.get((x['plano'], x['braco'], x['metrica']))
        if ref: x['conclusao'] = 'sem diferença comprovada: ' + ref
    json.dump(saida, open('/home/claude/auditoria/dados/medidas.json', 'w'), ensure_ascii=False, indent=1)
    filtro = sys.argv[1:] 
    for x in saida:
        if filtro and not any(f in x['plano'] + '/' + x['braco'] for f in filtro): continue
        print('%-20s %-14s %-34s %10.2f -> %10.2f %-6s %+7.1f%% [%+.1f; %+.1f] p=%.3f q=%.3f AA=%.1f%% %s' % (x['plano'], x['braco'], x['nome'][:34], x['base'], x['trat'], x['un'], x['pct'] or 0, *(x['ic_pct'] or [0, 0]), x['p'], x.get('q', 1), x['ruido_aa_pct'], '' if x['conclusao'].startswith('sem') else '<<< ' + x['conclusao']))
