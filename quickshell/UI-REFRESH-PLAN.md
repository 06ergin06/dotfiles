# Quickshell Arayüz Yenileme Planı

Bu doküman Quickshell barındaki görsel yenileme ve applet iyileştirmelerinin
adımlarını, tasarım kararlarını ve commit sırasını kaydeder.

## Hedefler

1. Kırmızı-siyah görünümü Nothing markasına yakın **gri-siyah monokrom** bir
   tasarıma çevirmek.
2. Power butonunu doğrudan `wlogout` açmak yerine bar içinde bir **aksiyon
   listesi** haline getirmek; seçim yapılınca komutu çalıştırmak.
3. Wi-Fi appletini düzgün hale getirmek: durum ikonu, tarama, ağ listesi,
   bağlan/bağlantıyı kes, şifreli ağlar için parola girişi.
4. Sol üstteki workspace noktalarını sabit ve **tıklanabilir** hale getirmek.

## Tasarım Dili

- Zemin: siyah (`#000000`) ve koyu gri tonları.
- Metin: kırık beyaz; ikincil metinler gri.
- Vurgu: beyaz; vurgu üzerindeki metin siyah.
- Kırmızı, sarı, pembe gibi renkli durum vurguları yerine gri tonları.
- Yuvarlak hatlar korunur; ekstra süsleme yok.

## Adımlar

### 0. Başlangıç (tamamlandı)

- [x] Önceki Bluetooth çalışmasını commit et.
- [x] Plan dokümanını ekle.

### 1. Tema

- [x] `Theme.qml` paletini monokrom gri-siyah olarak güncelle.
- [x] `Theme.iconFont` ekle ve appletlerde kullan.
- [x] Dosyalarda kalan renkli sabitleri (pembe, sarı, yeşil) tema renklerine çevir.
- [x] Beyaz vurgu üzerindeki toggle topuzu ve slider tutamacı kontrastını düzelt.
- [x] Commit: `feat(theme): switch applets to monochrome Nothing-inspired palette`

### 2. Power Menüsü

- [x] `PowerMenu.qml` bileşenini oluştur.
- [x] Bar'daki power pill'ini bu bileşene bağla.
- [x] Aksiyonlar: Lock, Logout, Suspend, Reboot, Shutdown.
- [x] Seçim yapılınca menüyü kapat ve komutu çalıştır.
- [x] Commit: `feat(bar): replace wlogout shortcut with in-bar power menu`

### 3. Wi-Fi Appleti

- [x] Bardaki ikonu bağlantı/güç durumuna göre renklendir.
- [x] Popup'a başlık, açma-kapama anahtarı ve tarama düğmesi ekle.
- [x] Ağları bağlı → kayıtlı → diğerleri sırasıyla listele.
- [x] Sinyal gücü çubukları, kilit ikonu ve durum metni göster.
- [x] Bağlan / Disconnect aksiyonları.
- [x] Şifreli ve kayıtsız ağlar için parola paneli (`connectWithPsk`).
- [x] Taramayı elle başlat; menü kapanınca durdur.
- [x] Boş durum ve hata mesajları.
- [x] Commit: `feat(wifi): rebuild network applet with scan and password support`

### 4. Workspace Göstergesi

- [x] Sadece içinde pencere olan workspace'leri göster.
- [x] Numarasız, sade noktalar kullan.
- [x] Aktif / dolu durumlarını ayırt et.
- [x] Noktalara tıklayınca hedef workspace'e geç.
- [x] Hover geri bildirimi ekle.
- [x] Hyprland Lua dispatcher biçimini kullan:
      `hl.dsp.focus({ workspace = <id> })`.
- [x] Commit: `fix(workspaces): show occupied dots and fix switching`

## Notlar

- SDDM teması (`red-black-sddm`) bu kapsamın dışında; istenirse ayrı ele alınır.
- Tarama davranışı: Bluetooth'da olduğu gibi Wi-Fi'de de menü açılışında
  otomatik tarama yapılmaz; yalnızca **Scan** düğmesiyle başlar ve menü
  kapanınca durur.
- Her adım ayrı commit olarak kaydedilir.
