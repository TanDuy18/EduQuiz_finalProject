import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 1. Import file chứa enum UserRole (Quan trọng)
import 'package:eduquiz/features/auth/data/auth_models.dart'; 

// 2. Sửa lại đúng đường dẫn tới 2 file Page của bạn (chú ý đuôi file và tên class)
import 'package:eduquiz/features/class/presentation/lecture_class_page.dart'; // Sửa lại cho đúng tên file bạn đã lưu
import 'package:eduquiz/features/class/presentation/assigned_page.dart';

class ClassRouterPage extends ConsumerWidget {
  const ClassRouterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    
    // Kiểm tra role
    if (user?.role == UserRole.LECTURER) {
      return LecturerClassListPage(); // <-- XÓA const Ở ĐÂY
    }
    
    // Mặc định trả về màn hình Bài được giao của sinh viên
    return AssignedPage(); // <-- XÓA const Ở ĐÂY
  }
}
