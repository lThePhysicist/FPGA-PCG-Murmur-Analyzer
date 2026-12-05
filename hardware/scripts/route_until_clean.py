"""Placement -> Freerouting -> import -> GND pour -> DRC -> design checks.
Freerouting is multi-threaded, so the result changes slightly between runs;
retry up to 8 times until every check passes."""
import subprocess, sys, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import shutil
_J25 = '/usr/lib/jvm/java-25-openjdk-amd64/bin/java'   # freerouting.jar needs Java 25
JAVA = _J25 if os.path.exists(_J25) else (shutil.which('java') or 'java')
py = '/usr/bin/python3'  # KiCad's pcbnew module lives in the system Python
cli = shutil.which('kicad-cli') or 'kicad-cli'

def run(*a):
    return subprocess.run(list(a), cwd=ROOT, capture_output=True, text=True, encoding='utf-8', errors='replace')

c = None
for attempt in range(1, 9):
    run(py, 'scripts/gen_pcb.py', 'place')
    r = run(JAVA, '-jar', 'tools/freerouting.jar', '-de', 'routing/FPGA_PCG_Analyzer.dsn',
            '-do', 'routing/FPGA_PCG_Analyzer.ses', '-mp', '40', '--gui.enabled=false')
    log = r.stdout + r.stderr
    open(os.path.join(ROOT, 'check', 'freerouting.log'), 'w', encoding='utf-8').write(log)
    if 'incomplete connections: 0, clearance violations: 0' not in log:
        print(f'attempt {attempt}: routing incomplete'); continue
    run(py, 'scripts/gen_pcb.py', 'import_ses')
    f = run(py, 'scripts/gen_pcb.py', 'finish')
    run(cli, 'pcb', 'drc', '--severity-all', '--schematic-parity', '--format', 'json',
        '-o', 'check/drc.json', 'FPGA_PCG_Analyzer.kicad_pcb')
    c = run(py, 'scripts/check_design.py')
    bad = [l for l in c.stdout.splitlines() if l.startswith('FAIL')]
    print(f'attempt {attempt}: ' + ('ALL CHECKS PASSED' if c.returncode == 0 else 'failed: ' + ' | '.join(bad)))
    if c.returncode == 0:
        print(f.stdout.strip()); print(c.stdout); sys.exit(0)
if c: print(c.stdout)
sys.exit(1)
