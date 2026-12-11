import 'package:flutter/material.dart';
import '../data/quiz_play_repository.dart';

class QuizResultPage extends StatelessWidget {
  const QuizResultPage({super.key, required this.attemptId, this.initial});
  final int attemptId;
  final PlayResult? initial;

  @override
  Widget build(BuildContext context) {
    final r = initial;
    if (r == null) {
      return const Scaffold(body: Center(child: Text('Chưa có kết quả')));
    }
    return Scaffold(
      appBar: AppBar(title: Text('Kết quả ${r.score10}/10')),
      body: ListView(
        children: [
          for (final q in r.questions)
            ListTile(
              title: Text(q.content),
              subtitle: Text(q.correct == true ? 'Đúng' : 'Sai'),
            ),
        ],
      ),
    );
  }
}
