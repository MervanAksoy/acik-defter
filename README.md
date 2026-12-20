# Açık Defter

Ücretsiz, uygulama hesabı gerektirmeyen iPad not defteri prototipi. Not defteri ve sayfa kotası yoktur; kullanılabilir alan iPad depolamasına bağlıdır. Uygulama ağ servisi kullanmaz.

## Çalıştırma
AcikDefter.xcodeproj dosyasını Xcode ile açın, bir iPad simülatörü seçin ve Run'a basın. Gerçek iPad için kendi geliştirme ekibinizi Signing & Capabilities altında seçin.

## Deneme
1. Yeni bir defter oluşturup kalemle yazın, farklı renge geçin, geri alın ve tekrar yazın.
2. Araya kareli veya çizgili sayfa ekleyin; sayfa değiştirince çizim kaybolmamalı.
3. Uygulamayı kapatıp açın; aynı defter ve çizimler gelmeli.
4. Dosyalar'dan çok sayfalı bir PDF açın, üstüne yazın ve dışa aktarın. Orijinal değişmeden kalmalı.
5. Gerçek iPad'de Apple Pencil gecikmesini, avuç temasını ve uzun bir PDF'yi ayrıca deneyin.

## Veri
Defter indeksi ve her sayfanın kalem verisi ayrı ve atomik yazılır. İçe aktarılan PDF cihazdaki bir kopyadır. Paylaşılan PDF okunabilir bir kopyadır, düzenlenebilir defter yedeği değildir. Uygulamayı silmeden önce önemli belgeleri dışa aktarın. Bulut senkronu ve düzenlenebilir yedek bu prototipte yoktur.

## 0.2
- Sayfa iki parmakla yakınlaştırılır; alt çubuktaki −, sığdır ve + da kullanılabilir.
- Desteklenen Pencil modellerinde çift dokunuş (ve varsa sıkma) sistemde seçili aracı, paleti veya önceki aracı kullanır.
- Noktalı araç serbest çizim içindir. Şekil menüsünden çizgi, dikdörtgen, elips ya da ok seçip çizim alanında sürükleyin.
- Ekle menüsü boş sayfa, Fotoğraflar’dan fotoğraf ve Dosyalar’dan PDF/fotoğraf ekler. Dosyalar mevcut sayfanın ardına ayrı sayfalar olarak eklenir.
- Debug doğrulaması: iPad simülatöründe `--verify-notes` ile 121 sayfa, eski not kaydı, PDF metnini koruma, fotoğraf/PDF ekleme ve karışık dışa aktarım, şekiller ve sayfa yakınlaştırma doğrulandı. Gerçek Apple Pencil hareketleri kullanıcı testi gerektirir.

## 0.3
- Kapaklı defter kitaplığı, ada göre arama ve her defterin ··· menüsünden dört desen veya kendi fotoğrafını seçme.
- Soldaki küçük sayfa önizlemelerinden doğrudan geçiş; yan şeridi alt çubuktaki düğme ile gizleme.
- Üstte dikdörtgen, daire ve üçgen; menüde toplam on şekil. Şekli seçtikten sonra sayfaya dokun, sürükleyerek boyutlandır veya + düğmesiyle görünür alanın ortasına yerleştir.
- Debug doğrulaması: yeni şekillerin çizgi geometrisi, minyatür render, fotoğraflı kapak kaydı ve yeniden açılış; önceki tüm dosya ve PDF testleri de tekrar geçti.

## 0.4
- Yeni defter oluştururken desen veya fotoğraf kapağını önizleyip seçin.
- Üstteki Yazı aracını seçip sayfaya dokunun. Dört yazı tipi, boyut, kalınlık ve renk seçilebilir; mevcut metne tekrar dokunarak düzenlenir. Yazı PDF çıktısında seçilebilir metin olarak kalır.
- Lazer aracı işaretçiyi kısa süre gösterir ve hiçbir şey kaydetmez veya PDF’ye eklemez.
- Simülatör doğrulaması: ilk kapak kaydı, fontlu metnin tekrar açılması ve PDF metin katmanına yazılması; lazerin kalıcı çizgi üretmemesi; önceki testler.
