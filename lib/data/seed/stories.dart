import '../models/story.dart';

/// Image ARASAAC de 500 px (auteur : Sergio Palao, licence CC BY-NC-SA,
/// attribution dans « À propos »). Mise en cache par `PictogramImage`.
String _arasaac(int id) =>
    'https://static.arasaac.org/pictograms/$id/${id}_500.png';

/// Une histoire prête à l'emploi. Le parent l'ajoute à l'enfant en un
/// appui : elle devient alors une [Story] de l'enfant, qu'il peut modifier.
/// Les phrases sont des données (comme les libellés des pictogrammes) :
/// courtes, à la première personne, au présent, en français et en arabe.
class StoryTemplate {
  const StoryTemplate({
    required this.id,
    required this.titreFr,
    required this.titreAr,
    required this.pages,
  });

  final String id;
  final String titreFr;
  final String titreAr;
  final List<StoryPage> pages;

  String titre(String language) => language == 'ar' ? titreAr : titreFr;

  /// Une nouvelle histoire de l'enfant (id vide : pas encore enregistrée),
  /// avec ses deux titres.
  Story toStory({DateTime? now}) {
    return Story(
      id: '',
      titreFr: titreFr,
      titreAr: titreAr,
      pages: pages,
      creeLe: now ?? DateTime.now(),
      modeleId: id,
    );
  }
}

final List<StoryTemplate> storyTemplates = [
  StoryTemplate(
    id: 'medecin',
    titreFr: 'Je vais chez le médecin',
    titreAr: 'أذهب إلى الطبيب',
    pages: [
      const StoryPage(
        image: 'assets/pictograms/maison.webp',
        texteFr: "Aujourd'hui, je vais chez le médecin.",
        texteAr: 'اليوم، أذهب إلى الطبيب.',
      ),
      StoryPage(
        image: _arasaac(2339),
        texteFr: 'Je vais en voiture avec maman ou papa.',
        texteAr: 'أذهب بالسيارة مع ماما أو بابا.',
      ),
      StoryPage(
        image: _arasaac(24633),
        texteFr: "J'attends dans la salle d'attente.",
        texteAr: 'أنتظر في غرفة الانتظار.',
      ),
      StoryPage(
        image: _arasaac(6561),
        texteFr: 'Le médecin me dit bonjour. Il est gentil.',
        texteAr: 'الطبيب يقول لي مرحبا. هو لطيف.',
      ),
      StoryPage(
        image: _arasaac(6000),
        texteFr: 'Le médecin écoute mon cœur. Je reste calme.',
        texteAr: 'الطبيب يسمع قلبي. أبقى هادئا.',
      ),
      const StoryPage(
        image: 'assets/pictograms/content.webp',
        texteFr: "C'est fini. Je suis fier de moi.",
        texteAr: 'انتهى. أنا فخور بنفسي.',
      ),
      const StoryPage(
        image: 'assets/pictograms/maison.webp',
        texteFr: 'Je rentre à la maison.',
        texteAr: 'أعود إلى البيت.',
      ),
    ],
  ),
  StoryTemplate(
    id: 'coiffeur',
    titreFr: 'Je vais chez le coiffeur',
    titreAr: 'أذهب إلى الحلاق',
    pages: [
      StoryPage(
        image: _arasaac(6587),
        texteFr: 'Je vais chez le coiffeur.',
        texteAr: 'أذهب إلى الحلاق.',
      ),
      StoryPage(
        image: _arasaac(36914),
        texteFr: "J'attends mon tour.",
        texteAr: 'أنتظر دوري.',
      ),
      StoryPage(
        image: _arasaac(8573),
        texteFr: "Je m'assois devant le miroir.",
        texteAr: 'أجلس أمام المرآة.',
      ),
      StoryPage(
        image: _arasaac(8616),
        texteFr: "Le coiffeur lave mes cheveux. L'eau est tiède.",
        texteAr: 'الحلاق يغسل شعري. الماء دافئ.',
      ),
      StoryPage(
        image: _arasaac(8084),
        texteFr: 'Il coupe mes cheveux. Ça ne fait pas mal.',
        texteAr: 'يقص شعري. هذا لا يؤلم.',
      ),
      StoryPage(
        image: _arasaac(2852),
        texteFr: 'Il me coiffe avec un peigne.',
        texteAr: 'يمشط شعري بالمشط.',
      ),
      const StoryPage(
        image: 'assets/pictograms/content.webp',
        texteFr: "J'ai une nouvelle coupe. Je suis content.",
        texteAr: 'عندي قصة شعر جديدة. أنا سعيد.',
      ),
    ],
  ),
  StoryTemplate(
    id: 'anniversaire',
    titreFr: 'Je vais à un anniversaire',
    titreAr: 'أذهب إلى عيد ميلاد',
    pages: [
      StoryPage(
        image: _arasaac(16649),
        texteFr: 'Je vais à un anniversaire.',
        texteAr: 'أذهب إلى عيد ميلاد.',
      ),
      StoryPage(
        image: _arasaac(25381),
        texteFr: "J'apporte un cadeau.",
        texteAr: 'أحمل هدية.',
      ),
      StoryPage(
        image: _arasaac(6944),
        texteFr: 'Je dis bonjour à mes amis.',
        texteAr: 'أقول مرحبا لأصدقائي.',
      ),
      StoryPage(
        image: _arasaac(24791),
        texteFr:
            "Il y a de la musique. Si c'est trop fort, je peux me "
            'boucher les oreilles.',
        texteAr: 'هناك موسيقى. إذا كانت عالية، يمكنني أن أسد أذني.',
      ),
      StoryPage(
        image: _arasaac(6960),
        texteFr: 'Tout le monde chante « Joyeux anniversaire ».',
        texteAr: 'الجميع يغني «عيد ميلاد سعيد».',
      ),
      StoryPage(
        image: _arasaac(39424),
        texteFr: 'Mon ami souffle les bougies.',
        texteAr: 'صديقي يطفئ الشموع.',
      ),
      StoryPage(
        image: _arasaac(25488),
        texteFr: 'Je mange une part de gâteau. Miam !',
        texteAr: 'آكل قطعة من الكعكة. لذيذ!',
      ),
    ],
  ),
  StoryTemplate(
    id: 'nouvelle_ecole',
    titreFr: 'Je vais dans une nouvelle école',
    titreAr: 'أذهب إلى مدرسة جديدة',
    pages: [
      const StoryPage(
        image: 'assets/pictograms/ecole.webp',
        texteFr: 'Je vais dans une nouvelle école.',
        texteAr: 'أذهب إلى مدرسة جديدة.',
      ),
      const StoryPage(
        image: 'assets/pictograms/cartable.webp',
        texteFr: 'Je prends mon cartable.',
        texteAr: 'آخذ حقيبتي المدرسية.',
      ),
      StoryPage(
        image: _arasaac(2456),
        texteFr: 'Je rencontre ma nouvelle maîtresse.',
        texteAr: 'أتعرف على معلمتي الجديدة.',
      ),
      StoryPage(
        image: _arasaac(9815),
        texteFr: 'Je découvre ma classe.',
        texteAr: 'أكتشف فصلي.',
      ),
      StoryPage(
        image: _arasaac(2255),
        texteFr: "Je vois d'autres enfants. Je peux dire bonjour.",
        texteAr: 'أرى أطفالا آخرين. يمكنني أن أقول مرحبا.',
      ),
      const StoryPage(
        image: 'assets/pictograms/aide.webp',
        texteFr: "Si j'ai besoin d'aide, je le dis à la maîtresse.",
        texteAr: 'إذا احتجت إلى مساعدة، أقول ذلك للمعلمة.',
      ),
      const StoryPage(
        image: 'assets/pictograms/maman.webp',
        texteFr: 'À la fin de la journée, maman vient me chercher.',
        texteAr: 'في آخر اليوم، تأتي ماما لتأخذني.',
      ),
    ],
  ),
  StoryTemplate(
    id: 'voiture',
    titreFr: 'Je fais un trajet en voiture',
    titreAr: 'أركب السيارة',
    pages: [
      StoryPage(
        image: _arasaac(2339),
        texteFr: 'Je fais un trajet en voiture.',
        texteAr: 'أقوم برحلة بالسيارة.',
      ),
      StoryPage(
        image: _arasaac(32374),
        texteFr: "Je m'assois dans mon siège.",
        texteAr: 'أجلس في مقعدي.',
      ),
      StoryPage(
        image: _arasaac(5962),
        texteFr: "J'attache ma ceinture. Clic !",
        texteAr: 'أربط حزام الأمان. كليك!',
      ),
      StoryPage(
        image: _arasaac(6458),
        texteFr: 'Papa ou maman conduit. Je reste assis.',
        texteAr: 'بابا أو ماما يقود السيارة. أبقى جالسا.',
      ),
      StoryPage(
        image: _arasaac(37487),
        texteFr: 'Je regarde par la fenêtre.',
        texteAr: 'أنظر من النافذة.',
      ),
      StoryPage(
        image: _arasaac(16807),
        texteFr: "Nous arrivons. J'attends qu'on m'ouvre la porte.",
        texteAr: 'وصلنا. أنتظر حتى يفتحوا لي الباب.',
      ),
    ],
  ),
];
