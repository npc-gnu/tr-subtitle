# tr-subtitle

Whisper ile yerel altyazı çıkarır, İngilizce altyazıyı Türkçeye çevirir ve iki altyazı izini FFmpeg ile MKV dosyasına ekler. `low`/`mid` profilleri OPUS-MT, `high` profili yerel TranslateGemma 12B kullanır. Model dosyaları ilk kurulumda indirilir; medya içeriği çevrimdışı işlenir.

## Desteklenen sistemler

- Linux x86_64 masaüstü (Ubuntu/Debian)
- Linux ARM64
- Termux / Android ARM64

Windows için kurulum betiği sağlanmıyor. Bu değişikliklerle x86_64 masaüstü kurulum yolu eklendi; bu ortamda gerçek x86_64 medya testi yapılmadı.

## Linux masaüstü kurulumu

Depoyu klonladıktan sonra Ubuntu/Debian'da sistem araçlarını ve Python sanal ortam desteğini kurun:

```bash
sudo apt update
sudo apt install -y python3 python3-venv python3-pip ffmpeg curl cmake git build-essential
cd tr-subtitle
python3 -m venv .venv
source .venv/bin/activate
./manage-ts.sh
```

`manage-ts.sh`, Python bağımlılıklarını sanal ortama kurar, CrispASR'ı derleyip `~/.local/bin/crispasr` konumuna yerleştirir ve seçtiğiniz Whisper profillerini hazırlar. Uygulama CrispASR'ı PATH üzerinde ya da bu kurulum konumunda bulur. Yeni terminal açınca da kullanmak için her oturumda sanal ortamı etkinleştirin. Model yönetimi için `curl` veya `wget` gereklidir.

Arch Linux'ta sistem araçlarını `sudo pacman -S python python-pip ffmpeg curl cmake git git-lfs base-devel` ile kurun, ardından yukarıdaki sanal ortam adımlarını uygulayın. High kurulumu CPU PyTorch kullanır; RX 550 resmî ROCm destek listesinde olmadığı için GPU hızlandırması varsayılmaz. 12B model çalışırken yüksek sistem belleği gerektirir.

## Termux kurulumu

Depoyu Termux'a alıp klasörüne girdikten sonra yöneticiyi çalıştırın:

```bash
pkg install -y git
cd tr-subtitle
./manage-ts.sh
```

Yönetici eksik Termux paketlerini ve Python bağımlılıklarını kurar, CrispASR'ı gerekirse derler ve seçtiğiniz modelleri indirir. Termux'ta PyAV kullanılmadığından uygulama Whisper ses çözümlemesi için sistem FFmpeg'ini kullanır. CPU int8 desteklemiyorsa Whisper float32 çalışır; bu daha çok bellek ve süre gerektirir.

## Profiller ve ayarlar

`manage-ts.sh` menüsünden profilleri kurabilir, varsayılan profili ve kalıcı FFmpeg seçeneklerini değiştirebilir, profil önbelleklerini kaldırabilirsiniz. İlk kurulumda menüden **Profilleri/modeli kur veya güncelle** seçin.

| Profil | Whisper | Çeviri |
| --- | --- | --- |
| `low` | `base` | OPUS-MT |
| `mid` (varsayılan) | `medium` | OPUS-MT |
| `high` | `large-v3` | TranslateGemma 12B |

`high` kurulumu TranslateGemma ve Whisper `large-v3` ağırlıklarını indirir. HF erişimi için Google model koşullarını hesabınızda kabul etmiş olmanız gerekir. Anahtar `hightranslater.env` içindeki `HF_TOKEN=...` veya `HUGGINGFACE_HUB_TOKEN=...` satırından okunur; dosya Git dışında tutulur. İndirme önce HF istemcisiyle, başarısız olursa Git LFS ile denenir. Betik TranslateGemma shard indeksini ve her ağırlık dosyasının gerçek içerik olduğunu kontrol eder; indirme ya da bağımlılık kurulumu başarısızsa profili kuruldu olarak bildirmez. Whisper `large-v3` önbelleğe indirilir, kurulum doğrulaması için CPU'da model yüklenir; ses çıkarımı çalıştırılmaz. 12B model yüksek RAM/GPU belleği ve disk alanı gerektirebilir.

Varsayılan profili uygulamada anlık olarak değiştirebilirsiniz:

```bash
./tr-subtitle -p low -i video.mkv --copy
./tr-subtitle --profiles mid -i video.mkv --copy
```

`./tr-subtitle --configure` uygulama içinden de varsayılan profili ve FFmpeg seçeneklerini kaydeder. Ayarlar `~/.config/tr-subtitle/config.json` dosyasındadır. Yönetici menüsünde boş FFmpeg girişi mevcut ayarları korur, `-` ise temizler. `manage-ts.sh --remove` kaldırma menüsünü açar; OPUS ve Whisper dosyaları için ayrı onay ister. `manage-ts.sh --install-profile low|mid|high` menüsüz kurulum sağlar.

## Çeviri modeli

Low/mid profillerinde `Helsinki-NLP/opus-mt-tc-big-en-tr` Q8_0 GGUF sürümüyle (yaklaşık 250 MB), high profilinde `google/translategemma-12b-it` Transformers ile yerelde çalışır. İki akış da altyazı satırlarını ayrı ayrı çevirir. [OPUS model kartı](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-tr), [GGUF deposu](https://huggingface.co/cstr/opus-mt-tc-big-en-tr-GGUF), [TranslateGemma model kartı](https://huggingface.co/google/translategemma-12b-it).

## Kullanım

```bash
./tr-subtitle -i video.mp4 --copy --language en
./tr-subtitle -i video.mp4 --copy --profiles low
./tr-subtitle -i video.mp4 --copy --english-exists
./tr-subtitle -i video.mp4 --copy --english-exists subtitles.srt
./tr-subtitle --input video1.mkv video2.mp4 --thread 2 --copy ./converted
./tr-subtitle -i ./films --thread 3 --except ./films/skip.mkv ./archive
./tr-subtitle -i video.mkv --english-exists video.mkv subtitles.srt
./tr-subtitle -i video.mkv -f -c:v libx265 -crf 28
```

`-i/--input` video/ses dosyası veya dizin alır; birden fazla yol verilebilir. Yalnızca desteklenen video ve ses uzantıları işlenir. `-t/--thread` eşzamanlı dosya sayısını belirler (varsayılan `1`), `-x/--except` dosya veya dizinleri atlar. `--english-exists`, gömülü İngilizce altyazıyı kullanır; birden fazla olası iz varsa seçim ister. Harici altyazı dosyaları tek dosyada doğrudan, çoklu girişte video/altyazı çiftleri olarak verilebilir. `-f/--ffmpeg` ek FFmpeg seçeneklerini alır ve komutun sonunda kullanılmalıdır.

Varsayılan işlem kaynak dosyasını günceller. `-c/--copy` kaynak dosyayı korur ve `<ad>_tr.mkv` üretir; hedef dizin veya tek dosya için kaynak/çıktı çifti de verilebilir. `--output` tek dosyanın hedefini belirler.

Çeviri ilerlemesi her 3 altyazıda bir çıktı yanındaki `.tr-subtitle-progress.json` dosyasına kaydedilir. Aynı komutu yeniden çalıştırmak altyazı çıkarımını ve tamamlanmış çevirileri sürdürür; başarılı işlem sonunda kayıt silinir.

## MKV altyazı yönetimi

Uygulamayı giriş dosyası olmadan veya `--mkv` ile çalıştırınca etkileşimli MKV menüsü açılır. Betikler için aynı işlemler `--mkv-action` ile kullanılabilir:

```bash
./tr-subtitle --mkv-action list -i video.mkv
./tr-subtitle --mkv-action extract -i video.mkv --mkv-stream 2 --mkv-output english.srt
./tr-subtitle --mkv-action add -i video.mkv --mkv-subtitle turkish.srt --mkv-language tur --mkv-title Türkçe
./tr-subtitle --mkv-action remove -i video.mkv --mkv-stream 2
./tr-subtitle --mkv-action remove -i . --mkv-subtitle all
./tr-subtitle --mkv-action rename -i video.mkv --mkv-stream 2 --mkv-title English --mkv-language eng
```

`-i` birden fazla dosya veya dizin kabul eder; dizinlerde desteklenen medya uzantıları taranır. `--mkv-subtitle all` yalnızca `remove` işleminde kullanılır ve her hedef dosyadaki tüm altyazı izlerini siler. Etkileşimli menüde `r` seçiliyken birden fazla akış numarası (ör. `3 4`) girilebilir; ad ve dil her akış için sorulur. Akış numarası `list` çıktısındaki global stream numarasıdır. Değişiklikler geçici MKV başarıyla oluşturulduktan sonra kaynak dosyanın yerine geçirilir.

## Geliştirme ve doğrulama

```bash
python -m py_compile tr-subtitle
bash -n manage-ts.sh
./tr-subtitle --help
```

Gerçek medya işleme için `ffmpeg`, `ffprobe`, faster-whisper, CrispASR ve OPUS GGUF gerekir. Modelleri, sanal ortamları ve medya/test çıktılarını Git'e eklemeyin. Masaüstü x86_64 üzerinde medya testi henüz yapılmadı.
