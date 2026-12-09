// Derin Öğrenme dönem projesi sunumu (10 slayt) üretici.
//
//   cd docs/sunum && npm install && node build_deck.js
//
// ml/results/ klasöründe Colab çıktıları (summary.csv, */history.json, figures/*.png)
// varsa tablolar, grafikler ve görseller otomatik dolar; yoksa yer tutucu gösterilir.
// Öğrenci numaralarını aşağıdaki EKIP dizisine yazın.
const fs = require("fs");
const path = require("path");
const pptxgen = require("pptxgenjs");

const ROOT = path.resolve(__dirname, "../..");
const RES = path.join(ROOT, "ml/results");
const OUT = process.argv[2] || path.join(__dirname, "Kombin_Uyum_Analizi_Sunum.pptx");
const ONLY = process.env.ONLY_SLIDE ? Number(process.env.ONLY_SLIDE) : null; // görsel kontrol için

const EKIP = [
  { ad: "Zeynep Tuğba Kurt", no: "[öğrenci no]",
    gorev: "Uyum puanı ve desen modelleri, veri hazırlama, deneyler, sunum" },
  { ad: "Rüya Taştan", no: "[öğrenci no]",
    gorev: "Mağaza eşleştirme, FastAPI servisi, gerçek fotoğraf etiketleme, mobil entegrasyon" },
];

// ---------- Renkler ve yazı tipleri ----------
const K = {
  plum: "3B1F3A", plumSoft: "5B2A4E", ink: "2A1B2E", muted: "6E6272",
  rose: "B23A5B", roseLight: "F7E4EA", tint: "F6F1F5", line: "E3D7DF",
  teal: "2F7A72", tealLight: "DDEFEC", gold: "C98F1C", white: "FFFFFF",
};
const HEAD = "Cambria";
const BODY = "Calibri";

// ---------- Sonuç dosyaları (varsa) ----------
const readJSON = (p) => (fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, "utf8")) : null);
function readCSV(p) {
  if (!fs.existsSync(p)) return null;
  const [head, ...lines] = fs.readFileSync(p, "utf8").trim().split(/\r?\n/);
  const cols = head.split(",");
  return lines.map((l) => Object.fromEntries(l.split(",").map((v, i) => [cols[i], v])));
}
const summary = readCSV(path.join(RES, "summary.csv"));
const d4hist = readJSON(path.join(RES, "d4_finetune_aux/history.json"));
const patMetrics = readJSON(path.join(RES, "pattern_effb0/metrics.json"));
const dataStats = readJSON(path.join(RES, "figures/data_stats.json"));
const fig = (n) => { const p = path.join(RES, "figures", n); return fs.existsSync(p) ? p : null; };
const resFile = (n) => { const p = path.join(RES, n); return fs.existsSync(p) ? p : null; };
const fmt = (v, d = 3) => (v === undefined || v === null || v === "" || isNaN(Number(v)) ? "—" : Number(v).toFixed(d));

// Desen sınıf sayıları: Colab çıktısı yoksa Polyvore meta verisinden hesaplanan beklenen değerler
const PATTERNS = ["duz", "cizgili", "kareli", "cicekli", "puantiyeli", "hayvan_deseni", "geometrik"];
const PAT_TR = ["Düz", "Çizgili", "Kareli", "Çiçekli", "Puantiyeli", "Hayvan d.", "Geometrik"];
let patCounts = [1877, 1009, 643, 1139, 153, 394, 131];
if (dataStats && dataStats.pattern_counts && dataStats.pattern_counts.train) {
  patCounts = PATTERNS.map((p) => dataStats.pattern_counts.train[p] || 0);
}

// ---------- Sunum ----------
const pres = new pptxgen();
pres.layout = "LAYOUT_WIDE"; // 13.33 x 7.5
pres.title = "Kombin Uyum Analizi - Derin Öğrenme Dönem Projesi";
pres.author = "Zeynep Tuğba Kurt, Rüya Taştan";
pres.theme = { headFontFace: HEAD, bodyFontFace: BODY };

const W = 13.333;
const MX = 0.6;
const FOOT = "Derin Öğrenme Dönem Projesi · Kombin Uyum Analizi";

pres.defineSlideMaster({
  title: "KAPAK",
  background: { color: K.plum },
  objects: [],
});
pres.defineSlideMaster({
  title: "ICERIK",
  background: { color: K.white },
  margin: [0.5, 0.6, 0.6, 0.6],
  objects: [
    { text: { text: FOOT, options: { x: MX, y: 7.05, w: 8, h: 0.3, fontFace: BODY, fontSize: 10, color: K.muted, margin: 0 } } },
    { placeholder: { options: { name: "title", type: "title", x: MX, y: 0.75, w: W - 2 * MX, h: 0.8,
      fontFace: HEAD, fontSize: 32, bold: true, color: K.plum, valign: "top", align: "left", margin: 0 }, text: "" } },
  ],
  slideNumber: { x: W - MX - 0.6, y: 7.05, w: 0.6, h: 0.3, fontFace: BODY, fontSize: 10, color: K.muted, align: "right" },
});

let slideNo = 0;
function newSlide(section, master = "ICERIK") {
  slideNo += 1;
  return slideNo;
}
function make(section, master, tag, title, build) {
  const n = newSlide();
  if (ONLY && ONLY !== n) return;
  if (!make.sections) make.sections = new Set();
  if (!make.sections.has(section)) { pres.addSection({ title: section }); make.sections.add(section); }
  const s = pres.addSlide({ masterName: master, sectionTitle: section });
  if (master === "ICERIK") {
    // Motif: bölüm etiketi (yuvarlatılmış hap)
    s.addText(tag, { shape: pres.shapes.ROUNDED_RECTANGLE, rectRadius: 0.15, x: MX, y: 0.32, w: 2.6, h: 0.32,
      fill: { color: K.roseLight }, color: K.rose, fontFace: BODY, fontSize: 11, bold: true, align: "center",
      valign: "middle", margin: 0, isTextBox: true, objectName: "bolum-etiketi" });
    s.addText(title, { placeholder: "title" });
  }
  build(s);
}

function card(s, x, y, w, h, fill = K.tint) {
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y, w, h, rectRadius: 0.08, fill: { color: fill }, line: { color: fill } });
}
function placeholderBox(s, x, y, w, h, text) {
  s.addText(text, { shape: pres.shapes.ROUNDED_RECTANGLE, rectRadius: 0.08, x, y, w, h,
    fill: { color: K.tint }, line: { color: K.line, dashType: "dash", width: 1 },
    color: K.muted, fontFace: BODY, fontSize: 14, italic: true, align: "center", valign: "middle", isTextBox: true });
}
function bullets(items, size = 15) {
  return items.map((t, i) => ({ text: t, options: { bullet: { indent: 16 }, breakLine: i < items.length - 1, paraSpaceAfter: 6 } }))
    .map((r) => ({ ...r, options: { ...r.options, fontSize: size } }));
}
const CHART_TXT = { catAxisLabelColor: K.muted, valAxisLabelColor: K.muted, catAxisLabelFontFace: BODY,
  valAxisLabelFontFace: BODY, catAxisLabelFontSize: 11, valAxisLabelFontSize: 10,
  dataLabelFontFace: BODY, dataLabelFontSize: 10, dataLabelColor: K.ink, titleFontFace: BODY,
  titleFontSize: 13, titleColor: K.ink, legendFontFace: BODY, legendFontSize: 11, legendColor: K.ink };

// ================= 1. PROBLEM TANIMI =================
make("1. Problem Tanımı", "KAPAK", "", "", (s) => {
  s.addText("DERİN ÖĞRENME DÖNEM PROJESİ", { x: MX, y: 0.55, w: 7, h: 0.35, fontFace: BODY, fontSize: 13,
    bold: true, color: "E8B9C6", charSpacing: 3, margin: 0, isTextBox: true });
  s.addText("Kombin fotoğrafından uyum puanı: renk, desen ve trend farkındalıklı CNN",
    { x: MX, y: 1.0, w: 7.4, h: 1.9, fontFace: HEAD, fontSize: 36, bold: true, color: K.white, valign: "top", margin: 0, isTextBox: true });
  s.addText([
    { text: "Problem. ", options: { bold: true, color: "E8B9C6" } },
    { text: "Kullanıcı bir kombin fotoğrafı yükler; sistem parçaların birbirine ve sezon trendlerine ne kadar uyduğunu 1-5 arasında puanlar ve nedenini açıklar.", options: { breakLine: true } },
    { text: "Önemi. ", options: { bold: true, color: "E8B9C6" } },
    { text: "Stil kararı öznel ve zaman alıcı; çevrim içi moda alışverişinde \"bu parçalar uyar mı?\" sorusu iade ve kararsızlığın başlıca nedenlerinden.", options: { breakLine: true } },
    { text: "Hedef çıktı. ", options: { bold: true, color: "E8B9C6" } },
    { text: "1-5 uyum puanı + renk paleti, renk uyumu, desenler ve öneri notları (mobil uygulamada canlı).", options: {} },
  ], { x: MX, y: 3.1, w: 7.2, h: 3.2, fontFace: BODY, fontSize: 15, color: K.white, valign: "top", paraSpaceAfter: 10, margin: 0, isTextBox: true });

  // Ekip kartı
  card(s, 8.35, 0.55, 4.4, 6.3, K.plumSoft);
  s.addText("Ekip ve görev dağılımı", { x: 8.65, y: 0.8, w: 3.9, h: 0.45, fontFace: HEAD, fontSize: 20, bold: true, color: K.white, margin: 0, isTextBox: true });
  EKIP.forEach((e, i) => {
    const y = 1.5 + i * 2.55;
    s.addText(e.ad, { x: 8.65, y, w: 3.9, h: 0.4, fontFace: BODY, fontSize: 17, bold: true, color: K.white, margin: 0, isTextBox: true });
    s.addText(`Öğrenci no: ${e.no}`, { x: 8.65, y: y + 0.42, w: 3.9, h: 0.32, fontFace: BODY, fontSize: 13, color: "E8B9C6", margin: 0, isTextBox: true });
    s.addText(e.gorev, { x: 8.65, y: y + 0.82, w: 3.9, h: 1.3, fontFace: BODY, fontSize: 14, color: K.white, valign: "top", margin: 0, isTextBox: true });
  });
  s.addNotes("Problem ve önemini 1 dakikada anlatın. Hedef çıktı: tek fotoğraftan 1-5 puan ve açıklama. Görev dağılımı yönerge gereği ilk slaytta.");
});

make("1. Problem Tanımı", "ICERIK", "1 · Problem ve veri", "Veri seti: Maryland Polyvore ve türetilmiş etiketler", (s) => {
  // Sol: büyük sayılar
  const stats = [["21.889", "gerçek kombin (Polyvore kullanıcıları)"], ["17.316 / 1.497 / 3.076", "train / val / test kombin"], ["7.076", "Han vd. uyumluluk testi (3.076 uyumlu, 4.000 uyumsuz)"]];
  stats.forEach(([big, small], i) => {
    const y = 1.75 + i * 1.05;
    s.addText(big, { x: MX, y, w: 4.3, h: 0.55, fontFace: HEAD, fontSize: 28, bold: true, color: K.rose, margin: 0, isTextBox: true });
    s.addText(small, { x: MX, y: y + 0.52, w: 4.3, h: 0.4, fontFace: BODY, fontSize: 13, color: K.muted, margin: 0, isTextBox: true });
  });
  // Orta: ön işleme adımları
  card(s, 5.1, 1.75, 4.0, 4.9);
  s.addText("Ön işleme ve etiketleme", { x: 5.35, y: 1.9, w: 3.6, h: 0.4, fontFace: HEAD, fontSize: 17, bold: true, color: K.plum, margin: 0, isTextBox: true });
  s.addText([
    { text: "Kolaj: ", options: { bold: true } }, { text: "kombinden en fazla 4 parça, 2×2, 448×448, beyaz zemin", options: { breakLine: true } },
    { text: "Uyumlu (gerçek): ", options: { bold: true } }, { text: "3 + 2·yüzdelik(log(1+beğeni)) → 3-5", options: { breakLine: true } },
    { text: "Uyumsuz: ", options: { bold: true } }, { text: "her parça aynı kategoriden başka kombinin parçasıyla değişir → 1", options: { breakLine: true } },
    { text: "Desen: ", options: { bold: true } }, { text: "ürün adından anahtar kelime (\"striped\", \"floral\"…) ile 7 sınıf, zayıf etiket", options: { breakLine: true } },
    { text: "Ayrım: ", options: { bold: true } }, { text: "Polyvore'un kendi train/val/test bölümü; 8.000 train kombin → 16.000 görsel", options: {} },
  ], { x: 5.35, y: 2.4, w: 3.6, h: 4.1, fontFace: BODY, fontSize: 14, color: K.ink, valign: "top", paraSpaceAfter: 8, margin: 0, isTextBox: true });
  // Sağ: desen sınıf dağılımı (yerel grafik)
  s.addChart(pres.charts.BAR, [{ name: "train", labels: PAT_TR, values: patCounts }], {
    x: 9.35, y: 1.65, w: 3.4, h: 5.0, barDir: "bar", chartColors: [K.rose], showTitle: true,
    title: "Desen sınıf dağılımı (train)", showValue: true, dataLabelPosition: "outEnd", showLegend: false,
    valGridLine: { style: "none" }, catGridLine: { style: "none" }, valAxisHidden: true, catAxisOrientation: "maxMin",
    ...CHART_TXT,
  });
  s.addNotes("Polyvore'da puan yok: beğeni sayısından türetiyoruz. Sınıflar dengesiz (puantiyeli ve geometrik az); eğitimde sınıf ağırlıklı kayıp kullanıldı.");
});

// ================= 2. YAPILAN ÇALIŞMALAR =================
make("2. Yapılan Çalışmalar", "ICERIK", "2 · Literatür", "Literatürde kombin uyumu nasıl çözülmüş?", (s) => {
  const hdr = (t) => ({ text: t, options: { bold: true, color: K.white, fill: { color: K.plum }, fontSize: 13 } });
  const rows = [
    [hdr("Çalışma"), hdr("Yaklaşım"), hdr("Polyvore sonucu"), hdr("Güçlü yön"), hdr("Zayıf yön")],
    ["Renk teorisi kuralları (klasik)", "Renk çemberi: analog, tamamlayıcı, triadik", "Öğrenme yok (bizim D1)", "Açıklanabilir, veri gerektirmez", "Stil, desen, bağlam yok"],
    ["SiameseNet (Veit vd. 2015)", "Parça çiftleri için CNN metrik öğrenme", "AUC 0,85 · FITB %52,0", "Basit, ikili uyum", "Kombini bütün olarak görmez"],
    ["Han vd. 2017", "Bi-LSTM: kombin = parça dizisi + görsel-anlamsal gömme", "AUC 0,90 · FITB %68,6", "Bütün kombin, metinle destek", "Yapay sıra varsayımı"],
    ["Vasileva vd. 2018", "Tür-farkında gömme (CSN), kategori çiftine özel uzay", "AUC 0,98 · FITB %86,1 (zor neg.: 0,93 / %65,0)", "Kategoriye duyarlı", "Ürün kategorisi etiketi gerekir"],
    ["Cucurull vd. 2019", "Graf sinir ağı, komşu ürün bağlamı", "AUC 0,99 · FITB %96,9 (k=15)", "En yüksek sonuç", "Bağlamsız (k=0) AUC 0,86; büyük ürün grafiği"],
  ];
  s.addTable(rows, { x: MX, y: 1.7, w: W - 2 * MX, colW: [2.35, 3.1, 2.55, 2.0, 2.13], fontFace: BODY, fontSize: 13, color: K.ink,
    border: { type: "solid", pt: 0.75, color: K.line }, fill: { color: K.white }, valign: "middle", rowH: 0.78, margin: 0.08 });
  s.addText("Sonuçlar makalelerin kendi tablolarından: Han vd. Tablo 1; Vasileva vd. Tablo 2-3; Cucurull vd. Tablo 1 (Maryland Polyvore, uyumluluk AUC ve boşluk doldurma (FITB) doğruluğu).",
    { x: MX, y: 6.6, w: W - 2 * MX, h: 0.35, fontFace: BODY, fontSize: 11, color: K.muted, italic: true, margin: 0, isTextBox: true });
  s.addNotes("Hepsi ayrı ürün görsellerinden oluşan setle çalışıyor. Bizim kullanıcı tek fotoğraf yüklüyor; bu yüzden doğrudan bu mimarileri alamadık.");
});

make("2. Yapılan Çalışmalar", "ICERIK", "2 · Karşılaştırma", "Mevcut çalışmalar ve bizim ihtiyacımız", (s) => {
  const crit = ["Tek fotoğraftan çalışır", "1-5 arası puan verir", "Neden açıklar (renk, desen, trend)", "Ürün kategorisi etiketi istemez", "Mobil servis için hafif"];
  const cols = ["Bi-LSTM", "Tür-farkında", "GNN", "Bizim model"];
  const M = [[0, 0, 0, 1], [0, 0, 0, 1], [0, 0, 0, 1], [1, 0, 1, 1], [0, 1, 0, 1]];
  const x0 = MX, y0 = 1.75, cw = 1.3, lw = 3.55, rh = 0.68;
  cols.forEach((c, j) => s.addText(c, { x: x0 + lw + j * cw, y: y0, w: cw, h: 0.5, fontFace: BODY, fontSize: 13, bold: true,
    color: j === 3 ? K.rose : K.plum, align: "center", valign: "middle", margin: 0, isTextBox: true }));
  crit.forEach((c, i) => {
    const y = y0 + 0.55 + i * rh;
    if (i % 2 === 0) s.addShape(pres.shapes.RECTANGLE, { x: x0, y, w: lw + 4 * cw, h: rh, fill: { color: K.tint }, line: { color: K.tint } });
    s.addText(c, { x: x0 + 0.1, y, w: lw - 0.1, h: rh, fontFace: BODY, fontSize: 14, color: K.ink, valign: "middle", margin: 0, isTextBox: true });
    M[i].forEach((v, j) => s.addText(v ? "✓" : "–", { x: x0 + lw + j * cw, y, w: cw, h: rh, fontFace: BODY, fontSize: 18, bold: true,
      color: v ? (j === 3 ? K.rose : K.teal) : "B9AEB9", align: "center", valign: "middle", margin: 0, isTextBox: true }));
  });
  // Sağ: önemli not
  card(s, 9.45, 1.75, 3.3, 4.6, K.roseLight);
  s.addText("Dikkat edilen nokta", { x: 9.7, y: 1.9, w: 2.9, h: 0.4, fontFace: HEAD, fontSize: 16, bold: true, color: K.rose, margin: 0, isTextBox: true });
  s.addText([
    { text: "Han vd.'nin uyumsuz örnekleri rastgele parçalardan oluştuğu için kategori bilgisiyle kolay ayırt edilebiliyor (Vasileva vd.).", options: { breakLine: true } },
    { text: "Biz negatifleri aynı kategoriden ürettik: model renk ve stile bakmak zorunda.", options: {} },
  ], { x: 9.7, y: 2.4, w: 2.9, h: 3.8, fontFace: BODY, fontSize: 14, color: K.ink, valign: "top", paraSpaceAfter: 10, margin: 0, isTextBox: true });
  s.addNotes("Karşılaştırmalı analiz: güçlü modeller ürün seti ve kategori istiyor. Bizim tercihimiz tek görüntü + açıklanabilir özellikler.");
});

// ================= 3. KENDİ ÇÖZÜMÜMÜZ =================
make("3. Kendi Çözümümüz", "ICERIK", "3 · Mimari", "Mimari: EfficientNet-B0 + renk/trend/desen özellik birleştirme", (s) => {
  const box = (x, y, w, h, t, fill, color = K.ink, size = 13, bold = false) => s.addText(t, {
    shape: pres.shapes.ROUNDED_RECTANGLE, rectRadius: 0.08, x, y, w, h, fill: { color: fill }, line: { color: fill },
    fontFace: BODY, fontSize: size, color, bold, align: "center", valign: "middle", margin: 4, isTextBox: true });
  const arrow = (x1, y1, x2, y2) => s.addShape(pres.shapes.LINE, { x: x1, y: y1, w: x2 - x1, h: y2 - y1, flipV: y2 < y1,
    line: { color: K.muted, width: 1.5, endArrowType: "triangle" } });
  const hArrow = (x1, x2, y) => s.addShape(pres.shapes.LINE, { x: x1, y, w: x2 - x1, h: 0,
    line: { color: K.muted, width: 1.5, endArrowType: "triangle" } });
  box(MX, 1.75, 1.7, 4.25, "Kombin\nfotoğrafı\n224×224", K.plum, K.white, 14, true);
  // Görsel kol (üst)
  box(2.75, 1.75, 2.6, 1.1, "EfficientNet-B0\n(ImageNet, MBConv ×16)", K.roseLight, K.ink, 13, true);
  box(5.75, 1.75, 1.9, 1.1, "Global ort.\nhavuzlama → 1280", K.tint);
  // El yapımı kol (alt)
  box(2.75, 3.55, 2.6, 0.75, "K-means renk paleti (5 renk)", K.tealLight);
  box(2.75, 4.4, 2.6, 0.75, "Desen CNN'i (7 sınıf)", K.tealLight);
  box(2.75, 5.25, 2.6, 0.75, "Trend renkleri, Lab ΔE", K.tealLight);
  box(5.75, 3.55, 1.9, 2.45, "Yardımcı vektör\n(30 → 64)\nHSV + oran, uyum,\ntrend, desen hist.,\ndesen çatışması", K.tint, K.ink, 12);
  box(8.05, 1.75, 1.5, 4.25, "Birleştir\n1280 + 64", K.plumSoft, K.white, 14, true);
  box(9.95, 3.25, 1.6, 1.25, "MLP\n256 → 1\nDropout .3/.2", K.tint);
  box(11.85, 3.25, 0.9, 1.25, "1-5\npuan", K.rose, K.white, 15, true);
  hArrow(2.3, 2.75, 2.3); hArrow(2.3, 2.75, 3.93); hArrow(2.3, 2.75, 4.78); hArrow(2.3, 2.75, 5.63);
  hArrow(5.35, 5.75, 2.3); hArrow(5.35, 5.75, 3.93); hArrow(5.35, 5.75, 4.78); hArrow(5.35, 5.75, 5.63);
  hArrow(7.65, 8.05, 2.3); hArrow(7.65, 8.05, 4.78);
  hArrow(9.55, 9.95, 3.88); hArrow(11.55, 11.85, 3.88);
  s.addText("Çıkış: 1 + 4·sigmoid(z)\nToplam ≈ 4,35 M parametre", { x: 9.95, y: 4.7, w: 2.8, h: 0.7, fontFace: BODY, fontSize: 12, color: K.muted, margin: 0, isTextBox: true });
  // Gerekçe
  s.addText([
    { text: "Neden CNN? ", options: { bold: true, color: K.plum } },
    { text: "Desen, doku ve renk geçişi yerel piksel örüntüleri; evrişim ve ağırlık paylaşımı bunları konumdan bağımsız öğrenir. Zaman ekseni olmadığı için RNN/LSTM gerekmez; ~16 bin görselle ViT yerine ön-eğitimli CNN ile transfer öğrenme daha veri-verimli.  ", options: {} },
    { text: "Neden EfficientNet-B0? ", options: { bold: true, color: K.plum } },
    { text: "ResNet50'nin (~25 M) beşte biri parametreyle benzer ImageNet doğruluğu; Colab T4'te hızlı eğitim, sunucuda CPU ile çalışır.", options: {} },
  ], { x: MX, y: 6.15, w: W - 2 * MX, h: 0.85, fontFace: BODY, fontSize: 13, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  s.addNotes("Geç birleştirme (late fusion): CNN görsel stili, el yapımı özellikler renk teorisi ve trend bilgisini taşır; açıklama notları da bu özelliklerden üretilir.");
});

make("3. Kendi Çözümümüz", "ICERIK", "3 · Eğitim", "Eğitim süreci ve hiperparametreler", (s) => {
  const hdr = (t) => ({ text: t, options: { bold: true, color: K.white, fill: { color: K.plum } } });
  const rows = [
    [hdr("Ayar"), hdr("Uyum puanı modeli"), hdr("Desen modeli")],
    ["Kayıp", "Smooth L1 (Huber)", "Ağırlıklı çapraz entropi + etiket yumuşatma 0,1"],
    ["Optimizasyon", "AdamW, ağırlık azaltma 1e-4", "AdamW, ağırlık azaltma 1e-4"],
    ["Öğrenme oranı", "Baş 1e-3 → ince ayar 1e-4 (kosinüs)", "Baş 1e-3 → ince ayar 1e-4"],
    ["Epoch / batch", "12 / 32, erken durdurma (4)", "10 / 64, erken durdurma (3)"],
    ["Veri artırma", "Rastgele kırpma, yatay çevirme, parlaklık/kontrast (renk tonu değişmez)", "Aynı"],
    ["Donanım", "Google Colab T4 GPU, karışık hassasiyet", "Google Colab T4 GPU"],
  ];
  s.addTable(rows, { x: MX, y: 1.75, w: 7.7, colW: [1.7, 3.2, 2.8], fontFace: BODY, fontSize: 13, color: K.ink,
    border: { type: "solid", pt: 0.75, color: K.line }, valign: "middle", rowH: 0.58, margin: 0.07 });
  // Sağ: iki aşamalı transfer öğrenme zaman çizelgesi
  card(s, 8.75, 1.75, 4.0, 4.65);
  s.addText("İki aşamalı transfer öğrenme", { x: 8.95, y: 1.9, w: 3.6, h: 0.4, fontFace: HEAD, fontSize: 16, bold: true, color: K.plum, margin: 0, isTextBox: true });
  const step = (y, n, t, d, c) => {
    s.addText(String(n), { shape: pres.shapes.OVAL, x: 8.95, y, w: 0.5, h: 0.5, fill: { color: c }, line: { color: c }, color: K.white,
      fontFace: BODY, fontSize: 15, bold: true, align: "center", valign: "middle", margin: 0, isTextBox: true });
    s.addText([{ text: t, options: { bold: true, breakLine: true } }, { text: d, options: { color: K.muted } }],
      { x: 9.6, y: y - 0.05, w: 3.0, h: 1.15, fontFace: BODY, fontSize: 13, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  };
  step(2.5, 1, "Epoch 1-3: omurga donuk", "Sadece birleştirme ve MLP başı eğitilir; ön-eğitimli özellikler bozulmaz.", K.teal);
  step(3.75, 2, "Epoch 4+: ince ayar", "Tüm ağ düşük öğrenme oranıyla güncellenir.", K.rose);
  step(5.0, 3, "Seçim: en iyi val MAE", "Test ve Han uyumluluk testi en iyi ağırlıkla bir kez ölçülür.", K.plum);
  s.addText("Tekrar üretilebilirlik: sabit tohum 42, tek Colab defteri (ml/notebooks/kombin_colab.ipynb), tüm çıktılar ml/results/ altında GitHub'da.",
    { x: MX, y: 6.05, w: 7.7, h: 0.6, fontFace: BODY, fontSize: 12, color: K.muted, italic: true, margin: 0, isTextBox: true });
  s.addNotes("Hiperparametreler kodda varsayılan; ml/training/train_scorer.py ve train_pattern.py.");
});

// ================= 4. SONUÇLAR =================
make("4. Elde Edilen Sonuçlar", "ICERIK", "4 · Sonuçlar", "Deney sonuçları (Polyvore test kümesi)", (s) => {
  const hdr = (t) => ({ text: t, options: { bold: true, color: K.white, fill: { color: K.plum } } });
  const order = ["D1", "D2", "D3", "D4"];
  const labels = { D1: "D1 Kural tabanlı (eğitimsiz)", D2: "D2 EffNet-B0, donuk omurga", D3: "D3 EffNet-B0 ince ayar, sadece görsel", D4: "D4 İnce ayar + renk/trend/desen" };
  const byKey = {};
  (summary || []).forEach((r) => { byKey[r.deney.split(" ")[0]] = r; });
  const rows = [[hdr("Deney"), hdr("MAE ↓"), hdr("Spearman ↑"), hdr("Doğruluk"), hdr("F1"), hdr("AUC"), hdr("Han AUC")]];
  order.forEach((k) => {
    const r = byKey[k] || {};
    const bold = k === "D4";
    rows.push([{ text: labels[k], options: { bold, align: "left" } }, fmt(r["test MAE"]), fmt(r["test Spearman"]), fmt(r["test Acc"]),
      fmt(r["test F1"]), fmt(r["test AUC"]), fmt(r["Han uyumluluk AUC"])].map((c) => (typeof c === "string" ? { text: c, options: { bold } } : c)));
  });
  s.addTable(rows, { x: MX, y: 1.75, w: 7.9, colW: [2.6, 0.8, 1.2, 1.1, 0.65, 0.7, 0.85], fontFace: BODY, fontSize: 13, color: K.ink,
    border: { type: "solid", pt: 0.75, color: K.line }, valign: "middle", rowH: 0.55, margin: 0.06, align: "center" });
  s.addText("Doğruluk/F1: puan > 2 ise \"uyumlu\". Han AUC: literatürle aynı 7.076 kombinlik test (biz kombin başına ilk 4 parçayı kullanıyoruz). Karşılaştırma: Han vd. Bi-LSTM 0,90.",
    { x: MX, y: 4.75, w: 8.05, h: 0.75, fontFace: BODY, fontSize: 12, color: K.muted, italic: true, margin: 0, isTextBox: true });
  if (summary) {
    const ks = order.filter((k) => byKey[k]);
    s.addChart(pres.charts.BAR, [
      { name: "Test AUC", labels: ks, values: ks.map((k) => Number(byKey[k]["test AUC"]) || 0) },
      { name: "Han AUC", labels: ks, values: ks.map((k) => Number(byKey[k]["Han uyumluluk AUC"]) || 0) },
    ], { x: 8.9, y: 1.65, w: 3.85, h: 4.0, barDir: "col", chartColors: [K.rose, K.teal], showTitle: true, title: "AUC karşılaştırması",
      showValue: true, dataLabelPosition: "outEnd", dataLabelFormatCode: "0.00", valAxisMinVal: 0, valAxisMaxVal: 1,
      valGridLine: { color: K.line, size: 0.5 }, catGridLine: { style: "none" }, showLegend: true, legendPos: "b", ...CHART_TXT });
  } else {
    placeholderBox(s, 8.9, 1.75, 3.85, 3.8, "Colab eğitiminden sonra\n`node build_deck.js`\nile tablo ve grafik otomatik dolar");
  }
  s.addText([
    { text: "Yorum: ", options: { bold: true, color: K.plum } },
    { text: summary ? "D1 → D4 farkı öğrenmenin katkısını, D3 → D4 farkı renk/trend/desen özelliklerinin katkısını gösterir." : "Beklenen: D4 en iyi; D1 ile fark öğrenmenin, D3 ile fark özellik birleştirmenin katkısı.", options: {} },
  ], { x: MX, y: 5.6, w: W - 2 * MX, h: 0.9, fontFace: BODY, fontSize: 14, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  s.addNotes("Ablasyon: D2 donuk, D3 ince ayar, D4 ince ayar + özellikler. Sayılar ml/results/summary.csv dosyasından.");
});

make("4. Elde Edilen Sonuçlar", "ICERIK", "4 · Analiz", "Kayıp eğrileri, desen modeli ve hata analizi", (s) => {
  // Sol: D4 kayıp eğrisi (yerel çizgi grafik)
  if (d4hist) {
    const ep = d4hist.map((h) => String(h.epoch));
    s.addChart(pres.charts.LINE, [
      { name: "train loss", labels: ep, values: d4hist.map((h) => h.train_loss) },
      { name: "val loss", labels: ep, values: d4hist.map((h) => h.val_loss) },
    ], { x: MX, y: 1.65, w: 4.1, h: 3.2, chartColors: [K.rose, K.teal], showTitle: true, title: "D4 kayıp (Smooth L1)",
      lineSize: 2, lineDataSymbolSize: 6, valGridLine: { color: K.line, size: 0.5 }, catGridLine: { style: "none" },
      showLegend: true, legendPos: "b", catAxisTitle: "epoch", showCatAxisTitle: true, ...CHART_TXT });
  } else placeholderBox(s, MX, 1.75, 4.1, 3.0, "D4 kayıp eğrisi\n(results/d4_finetune_aux/history.json)");
  // Orta: desen karışıklık matrisi (görsel; PowerPoint'te yerel ısı haritası yok)
  const cm = resFile("pattern_effb0/confusion_test.png");
  if (cm) s.addImage({ path: cm, x: 4.95, y: 1.65, w: 3.7, h: 3.13, altText: "Desen modeli karışıklık matrisi (test)" });
  else placeholderBox(s, 4.95, 1.75, 3.7, 3.0, "Desen karışıklık matrisi\n(results/pattern_effb0)");
  // Sağ: desen metrikleri
  card(s, 8.95, 1.75, 3.8, 3.0);
  const pt = patMetrics && patMetrics.test;
  s.addText("Desen modeli (test)", { x: 9.15, y: 1.9, w: 3.4, h: 0.35, fontFace: HEAD, fontSize: 15, bold: true, color: K.plum, margin: 0, isTextBox: true });
  s.addText(pt ? `%${(pt.acc * 100).toFixed(1)}` : "—", { x: 9.15, y: 2.35, w: 1.7, h: 0.7, fontFace: HEAD, fontSize: 30, bold: true, color: K.rose, margin: 0, isTextBox: true });
  s.addText("doğruluk", { x: 9.15, y: 3.05, w: 1.7, h: 0.3, fontFace: BODY, fontSize: 12, color: K.muted, margin: 0, isTextBox: true });
  s.addText(pt ? pt.macro_f1.toFixed(3) : "—", { x: 10.95, y: 2.35, w: 1.7, h: 0.7, fontFace: HEAD, fontSize: 30, bold: true, color: K.teal, margin: 0, isTextBox: true });
  s.addText("makro F1", { x: 10.95, y: 3.05, w: 1.7, h: 0.3, fontFace: BODY, fontSize: 12, color: K.muted, margin: 0, isTextBox: true });
  s.addText("Az örnekli sınıflar (puantiyeli, geometrik) ve gürültülü ad etiketleri hatanın ana kaynağı.", { x: 9.15, y: 3.5, w: 3.4, h: 1.1, fontFace: BODY, fontSize: 12, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  // Alt: hata analizi
  const ha = fig("hata_analizi.png");
  if (ha) s.addImage({ path: ha, x: MX, y: 5.0, w: 8.0, h: 1.2, altText: "En büyük hatalı test tahminleri", sizing: { type: "contain", w: 8.0, h: 1.2 } });
  else placeholderBox(s, MX, 5.0, 8.0, 1.2, "Hata analizi: en büyük hatalı 8 test örneği (figures/hata_analizi.png)");
  s.addText([
    { text: "Hata analizi: ", options: { bold: true, color: K.plum } },
    { text: ha ? "en çok yanılan örneklere bakarak yorumu buraya yazın (ör. az beğenili ama uyumlu kombinler = etiket gürültüsü)." : "Colab 7. adımdaki en büyük hatalı örnekler eğitimden sonra burada gösterilecek ve yorumlanacak.", options: {} },
  ], { x: 8.95, y: 5.0, w: 3.8, h: 1.5, fontFace: BODY, fontSize: 12, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  s.addNotes("Hata analizi yorumunu Colab'daki hata_analizi.png'ye bakarak güncelleyin.");
});

// ================= 5. DEMO =================
make("5. Demo / Uygulama", "ICERIK", "5 · Canlı demo", "Canlı demo: fotoğraftan puana", (s) => {
  const steps = [["Fotoğraf yükle", "Mobil uygulama veya Gradio arayüzü"], ["Tespit ve özellikler", "Kıyafet bölgeleri, renk paleti, desen CNN'i, trend"],
    ["CNN puanı", "OutfitScorer → 1-5"], ["Açıklama", "Renk düzeni, trend renkler, desen uyarısı, öneri"]];
  steps.forEach(([t, d], i) => {
    const y = 1.8 + i * 1.15;
    s.addText(String(i + 1), { shape: pres.shapes.OVAL, x: MX, y, w: 0.6, h: 0.6, fill: { color: i === 2 ? K.rose : K.plum },
      line: { color: i === 2 ? K.rose : K.plum }, color: K.white, fontFace: BODY, fontSize: 16, bold: true, align: "center", valign: "middle", margin: 0, isTextBox: true });
    s.addText([{ text: t, options: { bold: true, breakLine: true, fontSize: 16 } }, { text: d, options: { color: K.muted, fontSize: 13 } }],
      { x: MX + 0.8, y: y - 0.05, w: 4.2, h: 0.9, fontFace: BODY, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  });
  const shot = fig("demo_ekran.png");
  if (shot) s.addImage({ path: shot, x: 6.0, y: 1.7, w: 6.75, h: 4.4, altText: "Demo ekran görüntüsü", sizing: { type: "contain", w: 6.75, h: 4.4 } });
  else placeholderBox(s, 6.0, 1.75, 6.75, 4.3, "Demo ekran görüntüsü\n(ml/results/figures/demo_ekran.png olarak kaydedin)");
  s.addText("Çalıştırma: Colab defterinin 8. adımı (python demo_gradio.py --share) veya FastAPI servisi /analyze-image → mobil uygulama.",
    { x: MX, y: 6.35, w: W - 2 * MX, h: 0.45, fontFace: BODY, fontSize: 12, color: K.muted, italic: true, margin: 0, isTextBox: true });
  s.addNotes("Canlı demo: 2-3 hazır fotoğraf (uyumlu, çatışan renkli, çok desenli). İnternet koparsa yedek: ekran görüntüsü bu slaytta.");
});

make("5. Demo / Uygulama", "ICERIK", "5 · Değerlendirme", "Sınırlılıklar ve sonraki adımlar", (s) => {
  const col = (x, title, items, c) => {
    card(s, x, 1.75, 5.95, 3.55, c === K.rose ? K.roseLight : K.tealLight);
    s.addText(title, { x: x + 0.25, y: 1.9, w: 5.5, h: 0.4, fontFace: HEAD, fontSize: 18, bold: true, color: c, margin: 0, isTextBox: true });
    s.addText(bullets(items, 14), { x: x + 0.25, y: 2.4, w: 5.5, h: 2.8, fontFace: BODY, color: K.ink, valign: "top", margin: 0, isTextBox: true });
  };
  col(MX, "Sınırlılıklar", [
    "Alan farkı: eğitim beyaz zeminli ürün kolajı, kullanıcı ise giyilmiş fotoğraf yüklüyor",
    "Puan etiketi beğeniden türetildi; beğeni popülerliği de ölçer, sadece uyumu değil",
    "Desen etiketleri ürün adından, gürültülü; az örnekli sınıflar zayıf",
    "Trend listesi elle güncelleniyor; Polyvore kombinleri 2010'ların modası",
  ], K.rose);
  col(6.78, "Sonraki adımlar", [
    "Uygulamadan 30-50 gerçek fotoğrafı ekip puanlasın; gerçek fotoğraf MAE'si raporlansın",
    "DeepFashion2 ile kıyafet tespiti (YOLO) ve parça bazlı puanlama",
    "Parçalar arası dikkat (Transformer) ile bütün kombin modellemesi",
    "Kullanıcı geri bildirimiyle kişiselleştirilmiş ince ayar",
  ], K.teal);
  s.addText("Kaynaklar: Han, Wu, Jiang, Davis (2017) Learning Fashion Compatibility with Bidirectional LSTMs, ACM MM, arXiv:1707.05691 · Vasileva vd. (2018) Learning Type-Aware Embeddings for Fashion Compatibility, ECCV, arXiv:1803.09196 · Cucurull, Taslakian, Vazquez (2019) Context-Aware Visual Compatibility Prediction, CVPR, arXiv:1902.03646 · Tan, Le (2019) EfficientNet, ICML, arXiv:1905.11946 · Veri: github.com/xthan/polyvore-dataset (Apache-2.0) · Kod: github.com/zeyneptugbakurt/KombinApp",
    { x: MX, y: 5.55, w: W - 2 * MX, h: 1.2, fontFace: BODY, fontSize: 11, color: K.muted, valign: "top", margin: 0, isTextBox: true });
  s.addNotes("Soru-cevap için: neden LSTM değil (sıra yok), neden regresyon (1-5 puan isteniyor), alan farkı nasıl kapanır.");
});

// pptxgenjs ZIP'e klasör girdileri yazar; bazı bulut servisleri bunları açamaz, temizliyoruz.
const JSZip = require("jszip");
pres.write({ outputType: "nodebuffer" })
  .then((buf) => JSZip.loadAsync(buf))
  .then(async (zip) => {
    const clean = new JSZip();
    for (const n of Object.keys(zip.files)) {
      if (!zip.files[n].dir) clean.file(n, await zip.files[n].async("nodebuffer"), { createFolders: false });
    }
    return clean.generateAsync({ type: "nodebuffer", compression: "DEFLATE" });
  })
  .then((buf) => {
    fs.writeFileSync(OUT, buf);
    console.log("yazıldı:", OUT, "| slayt:", slideNo, "| sonuçlar:", summary ? "var" : "yok (yer tutucu)");
  });
