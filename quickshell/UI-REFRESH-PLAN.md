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

- [ ] `PowerMenu.qml` bileşenini oluştur.
- [ ] Bar'daki power pill'ini bu bileşene bağla.
- [ ] Aksiyonlar: Lock, Logout, Suspend, Reboot, Shutdown.
- [ ] Seçim yapılınca menüyü kapat ve komutu çalıştır.
- [ ] Commit: `feat(bar): replace wlogout shortcut with in-bar power menu`

### 3. Wi-Fi Appleti

- [ ] Bardaki ikonu bağlantı/güç durumuna göre renklendir.
- [ ] Popup'a başlık, açma-kapama anahtarı ve tarama düğmesi ekle.
- [ ] Ağları bağlı → kayıtlı → diğerleri sırasıyla listele.
- [ ] Sinyal gücü çubukları, kilit ikonu ve durum metni göster.
- [ ] Bağlan / Disconnect aksiyonları.
- [ ] Şifreli ve kayıtsız ağlar için parola paneli (`connectWithPsk`).
- [ ] Taramayı elle başlat; menü kapanınca durdur.
- [ ] Boş durum ve hata mesajları.
- [ ] Commit: `feat(wifi): rebuild network applet with scan and password support`

### 4. Workspace Göstergesi

- [ ] 1-10 arası sabit workspace noktaları göster (kullanılan ek ID'ler dahil).
- [ ] Aktif / dolu / boş durumlarını ayırt et.
- [ ] Noktalara tıklayınca `hyprctl dispatch workspace <id>` çalıştır.
- [ ] Hover geri bildirimi ve numara etiketi ekle.
- [ ] Commit: `feat(workspaces): make workspace dots fixed and clickable`

## Notlar

- SDDM teması (`red-black-sddm`) bu kapsamın dışında; istenirse ayrı ele alınır.
- Tarama davranışı: Bluetooth'da olduğu gibi Wi-Fi'de de menü açılışında
  otomatik tarama yapılmaz; yalnızca **Scan** düğmesiyle başlar ve menü
  kapanınca durur.
- Her adım ayrı commit olarak kaydedilir.
