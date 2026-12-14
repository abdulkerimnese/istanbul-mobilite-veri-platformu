-- Oturum 6 | Ödev: bir hafta önceyle karşılaştırma
-- Bu dosyayı siz dolduruyorsunuz. Çalıştırma, terminalde depo kökünden:
--   bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
-- Dosya kendi başına çalışır: ikinci kez çalıştığında aynı tabloyu verir.

-- Adım 1. lake.gold.kopru_haftalik tablosu
CREATE OR REPLACE TABLE lake.gold.kopru_haftalik
USING iceberg
AS
SELECT b.kopru, b.tarih, b.saat, b.ort_arac,
       g.ort_arac AS gecen_hafta,
       round(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
  ON  b.kopru = g.kopru
  AND b.saat  = g.saat
  AND g.tarih = date_sub(b.tarih, 7);


-- Adım 2. Bakım ekibinin sorusu: gece 03.00'te trafiği haftadan haftaya en çok oynayan köprü
-- Her köprü için saat 3 satırlarında fark'ın mutlak değerinin ortalaması (abs), büyükten küçüğe.
SELECT kopru, round(avg(abs(fark)), 1) AS ort_oynama
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_oynama DESC;

-- Performans notu. Her sorunun altındaki Cevap satırını doldurun; satırlar -- ile başlar.
-- 1. Spark Adım 1'deki join için hangi stratejiyi seçti? Planın hangi satırında gördünüz, neden bu stratejiyi seçti?
-- Cevap: Broadcast join. EXPLAIN planında BroadcastHashJoin satırı ve onun altında BroadcastExchange var.
-- Kaynak tablo lake.gold.kopru_saatlik tek dosya ve 209,5 KB (.files); bu, spark.sql.autoBroadcastJoinThreshold
-- eşiğinin (varsayılan 10 MB) çok altında. Spark küçük tablonun kopyasını her göreve gönderdi, shuffle gerekmedi;
-- SortMergeJoin iki tarafı da ağdan geçirip sıralardı.
-- 2. lake.gold.kopru_haftalik kaç dosyadan oluşuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: Tablo 1 dosyadan oluşuyor, dosya 262,8 KB (37.226 satır). Partition eklemezdim. Iceberg bir dosyayı
-- 512 MB'a kadar doldurur; partition her parçada yüzlerce MB olduğunda kazandırır. Uygulama 4'te günlük partition
-- 207 KB'lık tabloyu 343 küçük dosyaya böldü ve yıllık soruyu 3 kat yavaşlattı. Bu tablo da tek dosyaya sığıyor.
-- 3. Adım 2'nin sonucuna göre bakım ekibi geçen haftanın gece trafiğine hangi köprüde en az güvenebilir?
-- Cevap: Yavuz Sultan Selim Köprüsü. Gece 03.00'te trafiği haftadan haftaya ortalama 13,1 araç oynuyor; ikinci
-- sıradaki Haliç'in (7,2) yaklaşık iki katı. En güvenilir köprü 4,5 ile Galata Köprüsü.