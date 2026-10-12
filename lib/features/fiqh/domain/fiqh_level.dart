/// One stage of the Shafi'i fiqh curriculum — the books a student reads
/// together before moving on to the next.
///
/// The level's own name is localized chrome (see `FiqhLevelLabels`); its
/// books are Arabic titles, shown exactly as written in every interface
/// language.
class FiqhLevel {
  /// 1-based, and the order the levels are studied in.
  final int number;

  /// The books' Arabic titles, in reading order.
  final List<String> books;

  const FiqhLevel({required this.number, required this.books});

  /// The whole curriculum, in study order.
  static const all = [
    FiqhLevel(
      number: 1,
      books: ['سفينة النجاة', 'مقدمة الحضرمية', 'متن أبي شجاع'],
    ),
    FiqhLevel(
      number: 2,
      books: [
        'فتح القريب المجيب',
        'الياقوت النفيس',
        'عمدة السالك وعدة الناسك',
        'كفاية الأخيار في حل غاية الاختصار',
      ],
    ),
    FiqhLevel(
      number: 3,
      books: [
        'منهاج الطالبين — (حفظاً أو قراءة بضبط)',
        'كنز الراغبين',
        'مغني المحتاج',
      ],
    ),
    FiqhLevel(
      number: 4,
      books: [
        'تحفة المحتاج — (ابن حجر الهيتمي)',
        'روضة الطالبين وعمدة المفتين — (للإمام النووي)',
        'المجموع شرح المهذب — (للإمام النووي)',
      ],
    ),
  ];
}
