# tr-subtitle

Whisper ile yerel altyazı çıkarır, İngilizce altyazıyı Türkçeye çevirir ve iki altyazı izini FFmpeg ile MKV dosyasına ekler. `low`/`mid` profilleri OPUS-MT, `high` profili TranslateGemma 12B Q4_K_M, `datacenter` profili Hugging Face TranslateGemma 27B kullanır. High ve datacenter, Whisper large-v3 Q5_0 için aynı whisper.cpp GPU backend’lerini kullanır. Model dosyaları ilk kurulumda indirilir; medya içeriği çevrimdışı işlenir.

## Desteklenen sistemler

- Linux x86_64 masaüstü (Ubuntu/Debian)
- Linux ARM64
- Termux / Android ARM64

Windows için kurulum betiği sağlanmıyor. Linux x86_64 high profili RX 550 üzerinde Vulkan GPU çalıştırmasıyla doğrulandı. CUDA ve ROCm kurulum yolları eklenmiştir, ancak bu checkout’ta bu donanımlarla uçtan uca doğrulanmamıştır; düşük ve orta profiller CPU tabanlı faster-whisper kullanır.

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

`manage-ts.sh`, Python bağımlılıklarını sanal ortama kurar, CrispASR'ı derleyip `~/.local/bin/crispasr` konumuna yerleştirir ve seçtiğiniz Whisper profillerini hazırlar. High profili Ollama TranslateGemma Q4_K_M modelini; datacenter profili Transformers üzerinden TranslateGemma 27B BF16 modelini kurar. İki profil de whisper.cpp'yi algılanan GPU backend’iyle derler ve aynı large-v3 Q5_0 modelini kullanır. Otomatik öncelik CUDA, ROCm/HIP, Vulkan şeklindedir. Kurulumda `TR_SUBTITLE_GPU_BACKEND=cuda`, `rocm` veya `vulkan` ile seçim yapılabilir. CUDA için CUDA Toolkit/`nvcc`, ROCm için HIP SDK/`hipcc`, Vulkan için Vulkan SDK/`glslc` gereklidir. Datacenter profili için ayrıca donanıma uygun PyTorch (CUDA/ROCm), Transformers ve Accelerate gerekir. Uygulama CrispASR'ı PATH üzerinde ya da bu kurulum konumunda bulur. Yeni terminal açınca da kullanmak için her oturumda sanal ortamı etkinleştirin. Model yönetimi için `curl` veya `wget` gereklidir.

Arch Linux'ta sistem araçlarını `sudo pacman -S python python-pip ffmpeg curl cmake git git-lfs base-devel ollama` ile kurun, ardından yukarıdaki sanal ortam adımlarını uygulayın. GPU markanıza göre Ollama için CUDA, ROCm veya Vulkan runtime/backend paketini ve whisper.cpp derlemesi için ilgili SDK/toolkit’i kurun. Vulkan kullanan AMD/Intel GPU’larda sistem servisine GPU erişimi vermek için:

```bash
sudo usermod -aG render ollama
sudo systemctl enable --now ollama
sudo systemctl restart ollama
```

RX 550'ın 4 GB VRAM'i iki modeli birlikte taşıyamaz. Uygulama Whisper transkripsiyonundan önce Ollama çeviri modelini VRAM'den çıkarır, Whisper bitince TranslateGemma'yı yükler. TranslateGemma katmanları GPU ve sistem belleğini birlikte kullanır. Whisper tarafında `large-v3` Q5_0 quantize GGML dosyası (yaklaşık 1.1 GB) seçilen GPU backend’iyle ekran kartına yüklenir. Q5_0, Whisper'ın tam hassasiyetli dosyasından daha az yer ve VRAM kullanır.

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
| `high` | `large-v3` Q5_0 (CUDA, ROCm/HIP veya Vulkan GPU) | TranslateGemma 12B Q4_K_M (Ollama GPU backend’i) |
| `datacenter` | `large-v3` Q5_0 (high ile aynı GPU backend’i) | TranslateGemma 27B BF16 (Transformers, `device_map=auto`) |

`high` kurulumu Ollama'dan `translategemma:12b-it-q4_K_M` modelini, whisper.cpp kaynak kodunu ve Whisper `large-v3` Q5_0 GGML modelini indirir. whisper.cpp CUDA > ROCm/HIP > Vulkan araç önceliğiyle backend seçer; `TR_SUBTITLE_GPU_BACKEND` ile sabitlenebilir. Ollama servisi uygun GPU backend’iyle önceden çalışıyor olmalıdır. Uygulama her çeviri isteğinde Ollama'nın GPU bellek raporunu kontrol eder; GPU belleği kullanılmıyorsa high işlemini hata ile durdurur, sessizce CPU'da sürdürmez. Whisper seçilen GPU backend’ini açtığını doğrular; `--gpu-backend cuda|rocm|vulkan` çalıştırma anında ayarı geçersiz kılabilir ve o backend ile derlenmiş bir binary gerektirir. İki model aynı anda VRAM’de tutulmaz.

`datacenter` kurulumu `google/translategemma-27b-it` modelini yaklaşık 55 GB BF16 ağırlıkla `~/.local/share/tr-subtitle/translategemma-27b-it` dizinine indirir; Hugging Face hesabında Gemma kullanım koşullarını kabul edip `hf auth login` ile giriş yapın. Model `device_map=auto` ile görünür hızlandırıcılara dağıtılır. Datacenter profilini kurmak için önce makineye uygun CUDA/ROCm PyTorch'u kurun, sonra `./manage-ts.sh --install-profile datacenter` çalıştırın. Bu profil RX 550 gibi düşük VRAM'li kartlar için değildir.

Varsayılan profili uygulamada anlık olarak değiştirebilirsiniz:

```bash
./tr-subtitle -p low -i video.mkv --copy
./tr-subtitle --profiles mid -i video.mkv --copy
```

`./tr-subtitle --configure` uygulama içinden de varsayılan profili ve FFmpeg seçeneklerini kaydeder. Ayarlar `~/.config/tr-subtitle/config.json` dosyasındadır. Yönetici menüsünde boş FFmpeg girişi mevcut ayarları korur, `-` ise temizler. `manage-ts.sh --remove` kaldırma menüsünü açar; model dosyaları için ayrı onay ister. `manage-ts.sh --install-profile low|mid|high|datacenter` menüsüz kurulum sağlar.

## Çeviri modeli

Low/mid profillerinde `Helsinki-NLP/opus-mt-tc-big-en-tr` Q8_0 GGUF sürümüyle (yaklaşık 250 MB), high profilinde TranslateGemma 12B Q4_K_M Ollama ile, datacenter profilinde TranslateGemma 27B BF16 Hugging Face Transformers ile altyazı satırlarını ayrı ayrı çevirir. High ve datacenter Whisper `large-v3` Q5_0 modelini whisper.cpp CUDA, ROCm/HIP veya Vulkan ile çalıştırır. [OPUS model kartı](https://huggingface.co/Helsinki-NLP/opus-mt-tc-big-en-tr), [GGUF deposu](https://huggingface.co/cstr/opus-mt-tc-big-en-tr-GGUF), [TranslateGemma 12B](https://huggingface.co/google/translategemma-12b-it), [TranslateGemma 27B](https://huggingface.co/google/translategemma-27b-it), [Ollama TranslateGemma](https://ollama.com/library/translategemma), [whisper.cpp GPU backend’leri](https://github.com/ggml-org/whisper.cpp).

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

Whisper altyazı çıkarmayı bitirir bitirmez kaynak altyazıyı giriş dosyasının yanına `<girdi>.<Kaynak dili>.srt` adıyla yazar (İngilizce için `<girdi>.English.srt`). Bu dosya çeviri başarısız olsa veya yarıda kesilse bile kalır.

Yalnızca ses içeren girdilerde (ör. `.opus`, `.mp3`, `.flac`, `.m4a`, `.wav`) kapsayıcıya altyazı gömmek yerine iki SRT oluşturulur: `<ad>.<Kaynak dili>.srt` ve `<ad>.Turkish.srt` (İngilizce ses için `English`). Bu dosyalar her zaman ses dosyasının yanına yazılır; ses girdileri için `-c` veya `--output` gerekmez ve kullanılmaz. `-i` ile video ve ses dosyaları birlikte verilebilir; video seçenekleri video girdilerine uygulanırken ses SRT'leri kendi girdilerinin yanında oluşur.

Çeviri ilerlemesi her 3 altyazıda bir çıktı yanındaki `.tr-subtitle-progress.json` dosyasına kaydedilir. Aynı komutu yeniden çalıştırmak altyazı çıkarımını ve tamamlanmış çevirileri sürdürür; başarılı işlem sonunda kayıt silinir.

İlerleme tek bir satırda güncellenir. Altyazı çıkarımı sırasında toplam ve geçerli aşamanın kalan süreleri gösterilir; çeviri aşamasında yalnızca çevirinin kalan süresi gösterilir. Whisper ETA'sı whisper.cpp'in decode token sayısı ve decode süresinden, TranslateGemma ETA'sı Ollama'nın `eval_count`/`eval_duration` değerlerinden hesaplanır. İlk token hızı ölçülene kadar ETA “hesaplanıyor” görünür. High profilde uzun sesler 10 dakikalık parçalar halinde işlenir. Token/saniye normalde gizlidir; göstermek için `-tps` ya da `--tokens-per-second` ekleyin:

```bash
./tr-subtitle -i video.mp4 --tokens-per-second
```

Hatalar ekrana dosya adıyla yazılır. Ayrıntılı Python hata kaydını da saklamak için `--error-log` kullanın:

```bash
./tr-subtitle -i video.mp4 --copy --error-log tr-subtitle-errors.log
```

Bu dosya her hata için zaman damgası, dosya yolu ve ayrıntılı traceback ekler; mevcut günlük dosyasının sonuna yazar.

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

Gerçek medya işleme için `ffmpeg`, `ffprobe`, faster-whisper (low/mid), CrispASR ve OPUS GGUF gerekir. High profil GPU destekli Ollama, TranslateGemma Q4_K_M ve seçili CUDA/ROCm/Vulkan whisper.cpp large-v3 Q5_0 dosyalarını; datacenter profil Transformers/Accelerate ile TranslateGemma 27B BF16 modelini ve aynı whisper.cpp large-v3 dosyalarını kullanır. Arch Linux x86_64 + RX 550 üzerinde high modellerinin GPU çalışması kısa örneklerle doğrulandı; başka dağıtımlar ve uzun tam video akışı ayrıca denenmelidir. Modelleri, sanal ortamları ve medya/test çıktılarını Git'e eklemeyin.
