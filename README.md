# tr-subtitle

Yerel Whisper konuşma tanıma ve OPUS-MT çevirisiyle özgün ve Türkçe altyazı izlerini MKV dosyasına ekleyen komut satırı aracı. Medya işleme internet kullanmaz; modeller ilk kurulumda indirilir. Varsayılan Whisper modeli Ubuntu'da `small`, Termux'ta `base`'tir. `large` seçeneği sunulmaz.

## Termux kurulumu

Depoyu Termux içinde açıp çalıştırın:

```bash
./setup-model.sh
```

Betik Termux bağımlılıklarını kurar, `CrispASR` çeviri aracını derler, Whisper `base` modelini doğrular ve İngilizce-Türkçe OPUS-MT GGUF modelini indirir. İlk derleme telefonun hızına göre uzun sürebilir. Betiği yeniden çalıştırmak tamamlanmış kurulumları korur.

Termux'ta PyAV bulunmadığından uygulama faster-whisper ses çözümlemesini sistem FFmpeg'i ile yapar. CPU int8 desteği yoksa Whisper float32 kipinde çalışır; bu daha fazla bellek tüketir ve daha yavaştır.

## Ubuntu / proot kurulumu

```bash
sudo apt update
sudo apt install -y python3 python3-venv python3-pip ffmpeg curl cmake git build-essential
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
mkdir -p "$HOME/.local/share/tr-subtitle"
git clone --depth 1 https://github.com/CrispStrobe/CrispASR.git "$HOME/.local/share/tr-subtitle/CrispASR"
cmake -S "$HOME/.local/share/tr-subtitle/CrispASR" -B "$HOME/.local/share/tr-subtitle/CrispASR/build" -DCMAKE_BUILD_TYPE=Release -DGGML_OPENMP=ON
cmake --build "$HOME/.local/share/tr-subtitle/CrispASR/build" --config Release -j2 --target crispasr
export PATH="$HOME/.local/share/tr-subtitle/CrispASR/build/bin:$PATH"
./setup-model.sh
```

## Model

Çeviride `Helsinki-NLP/opus-mt-tc-big-en-tr` OPUS-MT modeli, Q8_0 GGUF sürümüyle kullanılır (yaklaşık 250 MB). Model İngilizceden Türkçeye çeviri içindir. OPUS-MT Marian tabanlı bir makine çevirisi modelidir; sohbet modeli gibi önceki altyazı satırlarını bağlam olarak tutmaz. Her altyazı satırı bağımsız çevrilir. Uzun bağlam denemeleriyle çevrim aralığını değiştirme işi henüz yapılmadı.

Model ilk kurulumda indirilir. Kaynak model [Helsinki-NLP/opus-mt-tc-big-en-tr](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-tr) lisans ve atıf bilgileriyle dağıtılır; GGUF dönüşümü `cstr/opus-mt-tc-big-en-tr-GGUF` deposundandır.

## Kullanım

```bash
./tr-subtitle video.mp4 --copy --language en
./tr-subtitle video.mp4 --copy --whisper-model base --language en
./tr-subtitle video.mp4 --copy --translation-model ~/models/opus.gguf
./tr-subtitle video.mp4 --copy --save 5
```

Varsayılan olarak işlem başarıyla tamamlanınca giriş dosyası aynı yolda MKV içeriğiyle atomik olarak değiştirilir. Uzantı `.mkv` değilse dosya adı korunur fakat uzantı da değişmez; oynatıcı uzantıya göre biçim seçiyorsa `.mkv` olarak yeniden adlandırın. `-c`/`--copy` kaynak dosyayı korur ve `video_tr.mkv` üretir. `--output yol.mkv` çıktı yolunu belirler. İki altyazı izi özgün metin ve Türkçe çeviridir; video/ses akışları yeniden kodlanmadan aktarılır.

Çeviri ilerlemesi varsayılan olarak her 3 altyazıda bir, çıktı dosyasının yanında `.tr-subtitle-progress.json` dosyasına kaydedilir. `-s 10` veya `--save 10` ile kayıt aralığını 10 altyazı yapabilirsiniz. Aynı komutu tekrar çalıştırmak, kaynak video ve model dosyaları değişmediyse kayıtlı Whisper dökümünü ve çevirileri kullanarak kaldığı yerden sürdürür. Başarılı işlem sonunda ilerleme dosyası silinir; yarıda kesilen işlemde dosyayı silmeyin.

## Sorun giderme

- `crispasr` bulunamıyorsa Termux'ta `./setup-model.sh` çalıştırın; Ubuntu'da `CrispASR/build/bin` dizinini `PATH` içine ekleyin.
- OPUS-MT yalnızca İngilizce kaynak metni destekler; İngilizce otomatik algılanmazsa `--language en` kullanın.
- 8 GB RAM'li telefonlarda Whisper `base` veya `tiny` seçmek bellek tüketimini azaltabilir. `small` daha iyi tanıma sunabilir ama CPU'da yavaştır.
- Tamamen çevrimdışı kullanım için Whisper önbelleği, OPUS GGUF dosyası ve `crispasr` binary'si cihazda kalmalıdır.
