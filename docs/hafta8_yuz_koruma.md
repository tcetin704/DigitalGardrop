# Hafta 8 – Yüz benzerliği iyileştirmesi

Web profilinde ön, yan, arka ve yakın plan yüz fotoğrafı kullanılır.
Mevcut 3 fotoğraflı profiller geçerliliğini korur; yeni yüz fotoğrafını eklemek için diğer üç fotoğrafı tekrar yüklemek gerekmez.
Ön fotoğraf üzerinde sürükleyerek işaretlenen baş bölgesi, aynı boyutta PNG alfa maskesinde korunacak alan olarak kullanılır; diğer bölgeler düzenlemeye açık kalır. Fotoğraf ve maske modele rehberlik eder; sonuç birebir kimlik garantisi değildir. Ön fotoğraf değişince eski maske taşınmaz.
Ön ve yakın plan fotoğraflar 2048 piksele kadar, diğer açılar 1536 piksele kadar saklanır; sıkıştırma kalitesi yükseltilmiştir. Görsel üretimin varsayılan kalitesi `high` (mevcut TryOn:Quality değerini korur); üretim zaman sınırı 240 saniye. Maliyet artabilir. Kullanıcı profilini ve yüz referansını silme hakkına sahiptir. Yeni referanslar yalnızca deneme onayı verildikten sonra OpenAI'a gönderilir.
