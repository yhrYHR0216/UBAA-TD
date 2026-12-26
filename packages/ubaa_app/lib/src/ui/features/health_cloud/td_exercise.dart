import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ubaa_app/domain.dart';

import '../../common/section.dart';
import '../../shared/feedback.dart';
import '../../theme.dart';

class TdExercisePage extends StatefulWidget {
  const TdExercisePage({super.key, required this.access});

  final TdExerciseAccess access;

  @override
  State<TdExercisePage> createState() => _TdExercisePageState();
}

class _TdExercisePageState extends State<TdExercisePage> {
  final _form = GlobalKey<FormState>();
  final _completed = TextEditingController();
  final _target = TextEditingController();
  TdProgress? _progress;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final progress = await widget.access.read() ?? (completed: 0, target: 32);
      if (!mounted) return;
      _completed.text = '${progress.completed}';
      _target.text = '${progress.target}';
      setState(() => _progress = progress);
    } on Object {
      // 保留读取失败状态，允许重试。
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final progress = (
      completed: int.parse(_completed.text),
      target: int.parse(_target.text),
    );
    setState(() => _saving = true);
    try {
      await widget.access.save(progress);
      if (!mounted) return;
      setState(() => _progress = progress);
      FocusScope.of(context).unfocus();
      UbaaFeedback.show(context, '已保存体锻进度', kind: UbaaFeedbackKind.success);
    } on Object {
      if (mounted) {
        UbaaFeedback.show(context, '保存失败，请重试', kind: UbaaFeedbackKind.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _open(String url) async {
    try {
      if (await widget.access.openUrl(Uri.parse(url))) return;
    } on Object {
      // 平台浏览器不可用时使用同一条提示。
    }
    if (mounted) {
      UbaaFeedback.show(context, '无法打开浏览器', kind: UbaaFeedbackKind.error);
    }
  }

  Future<void> _copyCampusUrl() async {
    try {
      await Clipboard.setData(
        const ClipboardData(text: 'http://10.212.28.38/index.php'),
      );
      if (mounted) {
        UbaaFeedback.show(context, '已复制健康云地址', kind: UbaaFeedbackKind.success);
      }
    } on Object {
      if (mounted) {
        UbaaFeedback.show(context, '复制失败，请重试', kind: UbaaFeedbackKind.error);
      }
    }
  }

  Widget _numberField(TextEditingController controller, String label, int min) {
    return TextFormField(
      controller: controller,
      enabled: !_saving,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, suffixText: '次'),
      validator: (text) {
        final number = int.tryParse(text ?? '');
        return number == null || number < min || number > 9999
            ? '请输入 $min 到 9999 之间的整数'
            : null;
      },
    );
  }

  Widget _progressForm(TdProgress progress) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${progress.completed} / ${progress.target} 次'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (progress.completed / progress.target).clamp(0.0, 1.0),
              semanticsLabel: '学期体锻进度',
            ),
            const SizedBox(height: 12),
            const Text('在健康云查询后填写已完成次数。进度仅保存在本机。'),
            _numberField(_completed, '已完成', 0),
            _numberField(_target, '学期目标', 1),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存进度'),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _completed.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('体锻（TD）')),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: ListView(
          padding: UbaaTheme.pageInsets(context, top: 8),
          children: [
            const UiSectionTitle('学期进度'),
            if (_loading)
              const LinearProgressIndicator(semanticsLabel: '正在读取体锻进度')
            else if (_progress case final progress?)
              _progressForm(progress)
            else
              ListTile(
                title: const Text('无法读取本机进度'),
                trailing: TextButton(onPressed: _load, child: const Text('重试')),
              ),
            const SizedBox(height: 16),
            const UiSectionTitle('TD 线每日参考时段（北京时间）'),
            const Card(
              child: Column(
                children: [
                  ListTile(title: Text('早上'), trailing: Text('07:30–10:00')),
                  ListTile(title: Text('中午'), trailing: Text('11:30–14:00')),
                  ListTile(title: Text('下午'), trailing: Text('15:30–20:00')),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const UiSectionTitle('校方入口'),
            ListTile(
              title: const Text('复制校园网健康云地址'),
              subtitle: const Text('在校园网内粘贴到浏览器查询官方次数'),
              trailing: const Icon(Icons.copy),
              onTap: _copyCampusUrl,
            ),
            ListTile(
              title: const Text('北航 VPN'),
              subtitle: const Text('校外登录后搜索健康云'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _open('https://e.buaa.edu.cn/'),
            ),
            ListTile(
              title: const Text('体育部通知'),
              subtitle: const Text('查看本学期开放安排和次数要求'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _open('https://tyb.buaa.edu.cn/ggfw/gzzd.htm'),
            ),
          ],
        ),
      ),
    ),
  );
}
