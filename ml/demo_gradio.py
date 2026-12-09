"""Canlı demo arayüzü (sunumdaki 9-10. slaytlar).

Kombin fotoğrafı yüklenir; 1-5 uyum puanı, renk paleti, renk uyumu, trend uyumu,
tespit edilen desenler ve öneri notları gösterilir.

    pip install gradio
    python demo_gradio.py            # ml/ klasöründen, weights/ içinde ağırlıklar
    python demo_gradio.py --share    # Colab'da herkese açık geçici bağlantı
"""
from __future__ import annotations

import argparse

import gradio as gr

from app.pipeline import OutfitAnalyzer

analyzer = OutfitAnalyzer()


def palette_html(hexes: list[str]) -> str:
    sw = "".join(f'<div style="width:48px;height:48px;background:{h};border:1px solid #ccc;'
                 f'border-radius:6px" title="{h}"></div>' for h in hexes)
    return f'<div style="display:flex;gap:8px">{sw}</div>'


def analyze(img):
    if img is None:
        return "Fotoğraf yükleyin.", "", ""
    r = analyzer.analyze(img)
    stars = "★" * round(r.score) + "☆" * (5 - round(r.score))
    src = "CNN modeli" if analyzer.scorer is not None else "kural tabanlı (model yok)"
    md = (f"## Uyum puanı: {r.score:.2f} / 5  {stars}\n"
          f"*Kaynak: {src}*\n\n"
          f"| Özellik | Değer |\n|---|---|\n"
          f"| Renk uyumu | %{r.color_harmony*100:.0f} |\n"
          f"| Trend uyumu | %{r.trend*100:.0f} |\n"
          f"| Desenler | {', '.join(r.patterns) or '-'} |\n")
    return md, palette_html(r.palette), "\n".join(f"- {n}" for n in r.notes)


with gr.Blocks(title="Kombin Uyum Analizi") as demo:
    gr.Markdown("# Kombin Uyum Analizi\nEfficientNet-B0 + renk/trend/desen özellikleri")
    with gr.Row():
        inp = gr.Image(type="pil", label="Kombin fotoğrafı")
        with gr.Column():
            out_md = gr.Markdown()
            out_pal = gr.HTML(label="Renk paleti")
            out_notes = gr.Markdown()
    gr.Button("Analiz et", variant="primary").click(analyze, inp, [out_md, out_pal, out_notes])

if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--share", action="store_true")
    demo.launch(share=ap.parse_args().share)
