# Oyuncu ağları (2.8.0)

`native/assets/players/` bu betiklerle üretilir. Kaynak: npm paketi `ara3d-data@1.3.0` (CC0-1.0): MakeHuman tabanlı
temel ağ, biçim hedefleri, iskelet, vücut/saç/kaş/kirpik/göz/ayakkabı vekilleri ve deri dokuları
(Data Collection AB, Joel Palmius, Jonas Hauquier; CC0). Paketin kodu çalıştırılmaz, yalnız veri dosyaları okunur.

```
npm pack ara3d-data@1.3.0 && mkdir ara3d-data && tar xzf ara3d-data-1.3.0.tgz -C ara3d-data
MH_ASSETS=ara3d-data/package/assets python3 tools/players/export.py /tmp/pm
SRC=/tmp/pm godot --headless --path native --script res://scripts/_import_players.gd
```

- `mh.py`: hedefleri çözer (idx ve değerler delta kodlu), atletik genç erkek gövdesi kurar.
- `convert.py`: vekil uydurma, MH kemik ağırlıklarını oyunun 18 kemiğine toplar, A-pozdan oyunun dinlenme pozuna (kollar aşağı) taşır.
- `export.py`: 6 yüz/vücut varyantı × LOD 0/1 + 5 saç; forma bölgesi için dinlenme konumu (CUSTOM0) ve kol/kafa/bacak ağırlığı (COLOR).
  Godot saat yönündeki üçgeni ön yüz sayar; dizinler ters çevrilir.
- Dokular `native/assets/players/tex/` (deri 1024², saç 512² LA).
