import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class CreateClassPage extends StatefulWidget {
  const CreateClassPage({super.key});

  @override
  State<CreateClassPage> createState() => _CreateClassPageState();
}

class _CreateClassPageState extends State<CreateClassPage> {
  // Quản lý controller cho các ô nhập liệu
  final _nameCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _semesterCtrl = TextEditingController();

  // Danh sách màu để chọn (giống ảnh)
  final List<Color> _colors = const [
    Color(0xFF1E88E5), // Xanh dương
    Color(0xFF00897B), // Xanh lá đậm
    Color(0xFF8E24AA), // Tím
    Color(0xFFF4511E), // Cam đất
    Color(0xFFD81B60), // Hồng đậm
  ];
  
  // Mặc định chọn màu đầu tiên
  int _selectedColorIndex = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subjectCtrl.dispose();
    _semesterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Nền trắng toàn màn hình
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Tạo lớp',
          style: AppTheme.heading(size: 20, fontWeight: FontWeight.w700, color: Colors.black),
        ),
        centerTitle: false,
        titleSpacing: 0,
      ),
      
      // PHẦN BODY CHỨA FORM
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ô nhập Tên lớp
            _buildLabel('Tên lớp'),
            _buildTextField(_nameCtrl, 'Lịch sử Đảng - Nhóm 3.1'),
            
            const SizedBox(height: 16),
            
            // Ô nhập Môn học (có thể đổi thành Dropdown sau này)
            _buildLabel('Môn học'),
            _buildTextField(_subjectCtrl, 'Lịch sử Đảng Cộng sản Việt Nam'),
            
            const SizedBox(height: 16),
            
            // Ô nhập Học kỳ
            _buildLabel('Học kỳ'),
            _buildTextField(_semesterCtrl, 'HK I 2026-2027'),
            
            const SizedBox(height: 20),
            
            // Chọn màu lớp
            _buildLabel('Màu lớp'),
            const SizedBox(height: 8),
            Row(
              children: [
                for (int i = 0; i < _colors.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedColorIndex = i),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _colors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            // Nếu được chọn thì viền đen dày 2px, không thì viền trong suốt
                            color: _selectedColorIndex == i ? Colors.black87 : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        // Tạo khoảng trống nhỏ bên trong viền (giống ảnh)
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _colors[i],
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Đoạn text hướng dẫn nhỏ màu xám
            Text(
              'Màu lớp để sinh viên tham gia sẽ được tạo tự động sau khi bạn bấm Tạo lớp.',
              style: AppTheme.body(size: 12, color: Colors.grey.shade500, height: 1.4),
            ),
          ],
        ),
      ),
      
      // NÚT TẠO LỚP Ở DƯỚI CÙNG
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: () {
                // TODO: Gọi API tạo lớp với các dữ liệu:
                // _nameCtrl.text, _subjectCtrl.text, _semesterCtrl.text, _colors[_selectedColorIndex]
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đang gọi API tạo lớp...')),
                );
                // Sau khi tạo xong: context.pop(); để quay lại danh sách lớp
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6), // Màu xanh giống ảnh
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Tạo lớp',
                style: AppTheme.heading(size: 16, color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Hàm tạo Label
  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: AppTheme.heading(size: 14, color: const Color(0xFF374151), fontWeight: FontWeight.w500),
      ),
    );
  }

  // Hàm tạo TextField
  Widget _buildTextField(TextEditingController controller, String hint) {
    return TextField(
      controller: controller,
      style: AppTheme.body(size: 15, color: Colors.black),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTheme.body(size: 15, color: Colors.grey.shade400),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD1D5DB)), // Viền xám
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5), // Viền xanh khi focus
        ),
      ),
    );
  }
}
