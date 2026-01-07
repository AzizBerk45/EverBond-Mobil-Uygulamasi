# 📱 EverBond (Miras Kasası) Uygulaması

Bu proje, kullanıcıların sevdiklerine gelecekte açılmak üzere dijital miraslar (mesaj, fotoğraf, video, ses kaydı) bırakmasını ve anılarını harita üzerinde konumlandırmasını sağlayan bir mobil uygulamadır.

## 🚀 Kullanılan Teknolojiler

Bu proje **Flutter** ile geliştirilmiştir.

* **Dil:** Dart
* **Framework:** Flutter (3.x)
* **IDE:** VS Code / Android Studio

### 📦 Kullanılan Temel Paketler:
* `Maps_flutter`: Anı haritası ve konum işaretleme için.
* `shared_preferences`: Verilerin yerel hafızada saklanması için.
* `image_picker`: Galeri ve kameradan medya seçimi için.
* `record` & `audioplayers`: Ses kaydı ve oynatma işlemleri için.
* `file_picker`: Cihazdan dosya seçimi için.
* `geolocator`: Kullanıcının anlık konumunu bulmak için.
* `intl`: Tarih formatlama işlemleri için.

## 📱 Test Ortamı

Uygulama aşağıdaki ortamlarda başarıyla test edilmiştir:

* **Platform:** Android
* **Cihaz:** Android Emulator (Pixel 4 API 36.1) ve Fiziksel Cihaz (Samsung Galaxy A55)
* **Min SDK:** 23
* **Target SDK:** 34

## ✨ Temel Özellikler

1.  **Geleceğe Mesaj (Miras Kasası):** Fotoğraf, video veya ses ekleyerek belirli bir tarihte açılacak kilitli mesajlar oluşturma.
2.  **Anı Haritası:** Harita üzerinde gezilen yerlere "iğne" bırakma, renk kodları ile kategorize etme ve medya ekleme.
3.  **Güvenlik:** Uygulama içi (simüle edilmiş) biyometrik kilit ve silme koruması.
4.  **Kişiselleştirme:** Koyu/Açık mod desteği ve dinamik tema ayarları.

---
*Geliştiriciler: [Aziz Berk Özkaynak-Yunus Emre Mutlu-Seher Derya Türk-Selinay Akbulut]*