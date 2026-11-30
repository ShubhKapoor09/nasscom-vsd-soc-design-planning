#!/usr/bin/env python3
"""Build PROJECT_REPORT.pdf from PROJECT_REPORT.md (markdown -> styled HTML -> headless Edge/Chrome).

Usage: python build_report_pdf.py <repo_dir> <browser.exe> [out.pdf]
Needs: pip install markdown
"""
import pathlib, re, subprocess, sys
import markdown

repo = pathlib.Path(sys.argv[1]).resolve()
browser = sys.argv[2]
out_pdf = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else repo / "PROJECT_REPORT.pdf"
GH = "https://github.com/ShubhKapoor09/nasscom-vsd-soc-design-planning/blob/main/"

md = (repo / "PROJECT_REPORT.md").read_text(encoding="utf-8")
body_md = md[md.index("## Abstract"):]                       # cover page is built separately
html = markdown.markdown(body_md, extensions=["tables", "fenced_code", "toc", "sane_lists"])

# images -> absolute file URIs; repo-relative links -> GitHub URLs; internal anchors untouched
html = re.sub(r'src="(?!https?:|file:)([^"]+)"', lambda m: f'src="{(repo / m.group(1)).as_uri()}"', html)
html = re.sub(r'href="(?!https?:|#|mailto:)([^"]+)"', lambda m: f'href="{GH}{m.group(1)}"', html)
# wrap each figure paragraph so it never splits across pages
html = re.sub(r"<p>(<img [^>]+>)</p>", r'<figure>\1</figure>', html)

img = lambda p: (repo / p).as_uri()
cover = f"""
<section class="cover">
  <div class="kicker">NASSCOM FutureSkills Prime &times; VLSI System Design (VSD)<br>Digital VLSI SoC Design and Planning &mdash; Project Report</div>
  <h1>RISC-V Based<br>System Design</h1>
  <p class="sub">From instruction set to silicon: a RISC-V SoC whose CPU is implemented on the
  SkyWater 130&nbsp;nm open PDK and verified running C firmware at gate level</p>
  <div class="art">
    <img src="{img('images/riscv_soc/rvsoc_block_diagram.svg')}">
    <img src="{img('images/day5/routed.png')}">
  </div>
  <table class="meta">
    <tr><td>Author</td><td>@ShubhKapoor09</td></tr>
    <tr><td>Repository</td><td>github.com/ShubhKapoor09/nasscom-vsd-soc-design-planning</td></tr>
    <tr><td>Process / flow</td><td>SkyWater SKY130A &middot; OpenLANE 1.0.2 &middot; RISC-V GCC 13.2 &middot; Icarus Verilog 12</td></tr>
    <tr><td>Key results</td><td>RV32I SoC &middot; 0.314 mm&sup2; CPU &middot; DRC 0 &middot; LVS clean &middot; firmware PASS on the routed gate-level netlist</td></tr>
  </table>
</section>
"""

css = """
@page { size: A4; margin: 17mm 16mm 18mm 16mm;
  @bottom-left  { content: "RISC-V Based System Design"; font: 8.5pt 'Segoe UI', sans-serif; color: #888; }
  @bottom-right { content: "Page " counter(page) " of " counter(pages); font: 8.5pt 'Segoe UI', sans-serif; color: #888; } }
@page :first { @bottom-left { content: none } @bottom-right { content: none } }
* { box-sizing: border-box; }
body { font-family: 'Segoe UI', 'Calibri', Arial, sans-serif; font-size: 10.2pt; line-height: 1.45; color: #1f2328; }
a { color: #0b5cad; text-decoration: none; }
h2 { font-size: 15.5pt; color: #0b3d75; border-bottom: 2px solid #0b5cad; padding-bottom: 3px;
     margin: 20px 0 9px; break-after: avoid; }
h3 { font-size: 12pt; color: #0b3d75; margin: 14px 0 6px; break-after: avoid; }
p { margin: 6px 0; }
table { border-collapse: collapse; width: 100%; margin: 8px 0 10px; font-size: 9pt; break-inside: avoid; }
th { background: #0b3d75; color: #fff; text-align: left; padding: 5px 7px; font-weight: 600; }
td { border-bottom: 1px solid #d0d7de; padding: 4px 7px; vertical-align: top; }
tr:nth-child(even) td { background: #f6f8fa; }
td img { width: 100%; }
code { font-family: Consolas, 'Cascadia Mono', monospace; font-size: 8.6pt; background: #eff2f5;
       padding: 0 3px; border-radius: 3px; }
pre { background: #0f172a; color: #e2e8f0; padding: 9px 11px; border-radius: 6px; font-size: 8.3pt;
      line-height: 1.35; white-space: pre-wrap; break-inside: avoid; }
pre code { background: none; color: inherit; padding: 0; font-size: inherit; }
figure { margin: 10px 0; text-align: center; break-inside: avoid; }
figure img { max-width: 100%; max-height: 118mm; }
em { color: #555; }
hr { display: none; }
ul { margin: 4px 0 6px 18px; padding: 0; }
.cover { height: 258mm; display: flex; flex-direction: column; break-after: page; }
.cover .kicker { font-size: 10.5pt; color: #0b5cad; font-weight: 600; letter-spacing: .3px; margin-top: 6mm; }
.cover h1 { font-size: 40pt; line-height: 1.05; color: #0b3d75; margin: 12mm 0 4mm; }
.cover .sub { font-size: 13pt; color: #444; max-width: 160mm; }
.cover .art { display: flex; gap: 6mm; align-items: center; margin: 12mm 0 10mm; }
.cover .art img { height: 82mm; border: 1px solid #d0d7de; border-radius: 6px; background: #fff; }
.cover .art img:first-child { width: 112mm; object-fit: contain; }
.cover .meta { margin-top: auto; font-size: 9.5pt; }
.cover .meta td:first-child { width: 32mm; font-weight: 600; color: #0b3d75; }
#contents + ol, h2#contents + ol { columns: 2; }
h2[id^="12-future"] { break-before: page; }
"""

doc = f"<!doctype html><html><head><meta charset='utf-8'><title>RISC-V Based System Design</title><style>{css}</style></head><body>{cover}{html}</body></html>"
html_path = out_pdf.with_suffix(".html")
html_path.write_text(doc, encoding="utf-8")

subprocess.run([browser, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                "--allow-file-access-from-files", "--run-all-compositor-stages-before-draw",
                "--virtual-time-budget=8000", f"--print-to-pdf={out_pdf}", html_path.as_uri()],
               check=True, timeout=180)
html_path.unlink()
print("wrote", out_pdf)
