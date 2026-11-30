# 0001 Mimari: batch, streaming ve tablo formatı

Durum: Önerildi
Tarih: 23 Kasım 2026

## Bağlam

İstanbul Mobilite Veri Platformu iki tür kaynaktan beslenir: aylık teslim
edilen CSV dosyaları (toplu ulaşım, trafik yoğunluğu) ve sürekli akan kart
geçiş olayları. Platformun iki farklı tüketicisi vardır:

- Aylık hat raporu: her ay kapandıktan sonra hat ve ilçe bazında yolcu
  toplamları. Bir gün gecikme kabul edilir.
- Durak yoğunluğu: 5 dakikadan eski olmayan geçiş sayıları ve eşik alarmı.

Aynı tablolar DuckDB ve Spark tarafından okunup yazılacaktır. Ekip küçüktür
ve lab ortamı 2 çekirdekli tek bir Codespace'tir.

## Karar

Aylık dosyalar batch olarak bronze, silver ve gold katmanlarından geçer;
geçiş olayları Kafka ve Structured Streaming ile aynı kataloğa yazılır;
tablo formatı Apache Iceberg, katalog Apache Polaris (REST) olur.

## Gerekçe

- Aylık rapor bir gün gecikmeyi kabul eder; batch iş günde birkaç dakika
  çalışır, sürekli çalışan bir bileşen gerektirmez.
- Durak yoğunluğu en geç 5 dakikada güncellenmelidir; bu hedefe batch ile
  ulaşılamaz, akış işleme gerekir.
- DuckDB ve Spark aynı Iceberg tablosunu kopyalamadan okur ve yazar:
  bronze.toplu_ulasim tablosunu DuckDB yazdı, Spark okudu.
- Iceberg snapshot'ları sayesinde her yükleme geri alınabilir ve önceki
  hale dönülebilir (AT VERSION ile sınandı).

Elenen seçenekler:

- Bütün veriyi Kafka ve akış motoru üzerinden işlemek: akış işi gün boyu
  çalışır ve maliyet üretir, oysa aylık rapor bir gün gecikmeyi kabul eder.
- Delta Lake: Databricks dışında DuckDB ile yazma desteği sınırlıdır;
  REST kataloğuyla çok motorlu kullanım için Iceberg daha uygundur.
- Tablo formatı olmadan düz Parquet klasörü: yarıda kalan yazma, aynı anda
  yazan iki motor ve geçmişe dönüş için garanti vermez.

## Sonuçlar

- İş: iki ayrı pipeline (batch ve streaming) kurulup bakımı yapılacak;
  batch zinciri Airflow ile zamanlanacak (Oturum 9), akış işi Oturum 7'de
  kurulacak.
- Maliyet: akış işi ve Kafka sürekli çalışır; batch işler yalnızca ayda
  birkaç kez çalışır.
- Risk: iki yolun aynı tabloya yazması şema uyumu gerektirir; Polaris
  kataloğu tek hata noktasıdır. Eski snapshot'lar temizlenmezse depolama
  büyür.