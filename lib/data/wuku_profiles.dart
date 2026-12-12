class WukuProfile {
  final String exampleWetonn;
  final String summary;
  final String sourceNote;

  const WukuProfile({
    required this.exampleWetonn,
    required this.summary,
    required this.sourceNote,
  });
}

/// Source-derived examples from:
/// Departemen Pendidikan dan Kebudayaan, Primbon Pawukon Bayi Lahir (1988).
/// These describe entries tied to specific birth weton examples, not every
/// person born in the named wuku. Missing entries are intentionally not guessed.
const Map<int, WukuProfile> wukuProfiles = {
  1: WukuProfile(
    exampleWetonn: 'Contoh weton Sinta yang berbeda pada naskah',
    summary: 'Satu uraian menyebut tutur halus dan pandai berbicara; contoh weton Sinta yang lain menggambarkan pikiran tajam dan mudah tersinggung.',
    sourceNote: 'Variasi uraian pada weton tertentu. Tidak boleh digeneralisasi kepada semua kelahiran Sinta.',
  ),
  2: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Landep',
    summary: 'Naskah memberi contoh watak banyak bicara.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  3: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Wukir',
    summary: 'Naskah menggambarkan ketekunan, ketelitian, keterampilan, dan kemauan yang kuat.',
    sourceNote: 'Ringkasan contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  6: WukuProfile(
    exampleWetonn: 'Kamis Paing',
    summary: 'Salah satu uraian Gumbreg menggambarkan ketajaman pikiran.',
    sourceNote: 'Terkait contoh weton Kamis Paing; bukan sifat universal seluruh kelahiran Gumbreg.',
  ),
  9: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Julungwangi',
    summary: 'Salah satu uraian mengaitkannya dengan kebesaran hati nurani.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  10: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Sungsang',
    summary: 'Salah satu uraian menyebut suka duka yang silih berganti.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  13: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Langkir',
    summary: 'Salah satu uraian naskah menggambarkan rasa penasaran.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  14: WukuProfile(
    exampleWetonn: 'Jumat Pon',
    summary: 'Salah satu uraian Mandasia memberi keterangan “kuat”.',
    sourceNote: 'Contoh weton Jumat Pon pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  15: WukuProfile(
    exampleWetonn: 'Contoh pada entri Julung Pujud',
    summary: 'Naskah menggambarkan periang dan tenang.',
    sourceNote: 'Ringkasan satu contoh; nama dalam naskah ditulis dengan variasi ejaan.',
  ),
  17: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Kuru Welut',
    summary: 'Salah satu uraian menyebut selalu gembira dan rezeki yang mengalir.',
    sourceNote: 'Ringkasan contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  18: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Marakeh',
    summary: 'Salah satu uraian menyebut tidak senang banyak makan.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  21: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Maktal',
    summary: 'Salah satu uraian menggambarkan tahan menerima perkataan orang lain.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  22: WukuProfile(
    exampleWetonn: 'Sabtu Wage',
    summary: 'Salah satu uraian Wuye menggambarkan cekatan dalam pekerjaan.',
    sourceNote: 'Contoh weton Sabtu Wage pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  23: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Manahil',
    summary: 'Salah satu uraian menggambarkan ketelitian dalam berbagai hal.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  26: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Wugu',
    summary: 'Salah satu uraian naskah menggambarkan sifat angkuh.',
    sourceNote: 'Ringkasan satu contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  28: WukuProfile(
    exampleWetonn: 'Contoh dalam entri Kulawu',
    summary: 'Salah satu uraian menggambarkan rajin bekerja, tetapi kurang pandai menyimpan kekayaan.',
    sourceNote: 'Ringkasan contoh pada Primbon Pawukon Bayi Lahir (1988).',
  ),
  30: WukuProfile(
    exampleWetonn: 'Minggu Kliwon',
    summary: 'Salah satu uraian Watugunung menyebut dikasihi banyak orang dan kebahagiaan yang datang belakangan.',
    sourceNote: 'Contoh weton Minggu Kliwon; bukan kepastian nasib atau sifat seseorang.',
  ),
};
