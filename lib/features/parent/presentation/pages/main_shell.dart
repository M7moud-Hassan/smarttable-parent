import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/share/widgets/app_bottom_nav.dart';
import '../../../../core/share/widgets/app_motion.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../injections/injection_main.dart';
import '../bloc/notifications/notifications_bloc.dart';
import '../bloc/students/students_bloc.dart';
import 'account_page.dart';
import 'home_page.dart';
import 'notifications_page.dart';

/// حاضنة التبويبات الثلاثة (B1 / B2 / B3).
///
/// التبويبات تعيش في `IndexedStack` لا في `Navigator`: التنقّل بينها لا يُعيد
/// تحميل الشاشة ولا يفقد موضع التمرير، وهو ما يجعل شريط الأبناء يبدو ثابتاً
/// كما في التصميم.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = ParentTab.home});

  final ParentTab initialTab;

  /// يفتح تبويباً من شاشة داخلية: الشاشات الداخلية تعرض الشريط السفلي نفسه،
  /// وضغط تبويب منه يعود إلى الحاضنة عليه لا يفتح نسخة ثانية فوقها.
  static void openTab(ParentTab tab) =>
      AppUtils.goAndReplace(MainShell(initialTab: tab));

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  late ParentTab _tab = widget.initialTab;

  // البلوكان يعيشان فوق التبويبات لأن كليهما يخدم أكثر من تبويب: الأبناء
  // يظهرون في الرئيسية والشريط الجانبي، وعدّاد الإشعارات يظهر على الشريط
  // السفلي في كل تبويب. يُحتفَظ بهما كحقلين لا يُعاد إنشاؤهما مع كل `build`،
  // كي يمكن إعادة طلب الإشعارات عند فتح تبويبها دون فقد حالتهما الحالية.
  late final _studentsBloc = bloc<StudentsBloc>()..add(GetStudentsEvent());
  late final _notificationsBloc = bloc<NotificationsBloc>()
    ..add(const GetNotificationsEvent());

  /// ينقل إلى تبويب من خارج الشريط — إشعار يفتح شاشته مثلاً. وفتح تبويب
  /// الإشعارات يعيد طلبها من الخادم دومًا، فلا يبقى إشعارٌ وصل بعد آخر جلب
  /// غائبًا عن القائمة حتى تُعاد فتح التطبيق.
  void select(ParentTab tab) {
    setState(() => _tab = tab);
    if (tab == ParentTab.notifications) {
      _notificationsBloc.add(const GetNotificationsEvent());
    }
  }

  @override
  void dispose() {
    _studentsBloc.close();
    _notificationsBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _studentsBloc),
        BlocProvider.value(value: _notificationsBloc),
      ],
      child: Stack(
        children: [
          for (final (tab, page) in [
            (
              ParentTab.notifications,
              NotificationsPage(tab: _tab, onTab: select)
            ),
            (ParentTab.home, HomePage(tab: _tab, onTab: select)),
            (ParentTab.account, AccountPage(tab: _tab, onTab: select)),
          ])
            Positioned.fill(
              child: IgnorePointer(
                ignoring: _tab != tab,
                child: AnimatedOpacity(
                  opacity: _tab == tab ? 1 : 0,
                  duration: AppMotion.normal,
                  curve: Curves.easeOutCubic,
                  child: AnimatedSlide(
                    offset: _tab == tab ? Offset.zero : const Offset(0, .015),
                    duration: AppMotion.normal,
                    curve: Curves.easeOutCubic,
                    child: page,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
