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
  Timer? _midnight;

  void _scheduleNewDay() {
    final now = TdProgress.beijing(DateTime.now());
    final tomorrow = DateTime.utc(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleNewDay();
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduleNewDay();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final progress = await widget.access.read() ?? const TdProgress();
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
    final current = _progress!;
    await _persist(
      TdProgress(
        completed: int.parse(_completed.text),
        target: int.parse(_target.text),
        date: current.date,
        periods: current.periods,
      ),
    );
  }

  Future<void> _persist(TdProgress progress, {bool daily = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.access.save(progress);
      if (!mounted) return;
      setState(() => _progress = progress);
      if (daily) return;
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
      decoration: InputDecoration(
        labelText: label,
        suffixText: '次',
        errorMaxLines: 3,
      ),
      validator: (text) {
        final number = int.tryParse(text ?? '', radix: 10);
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
            Wrap(
              spacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${progress.completed} / ${progress.target} 次',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  progress.completed >= progress.target
                      ? '已达到目标'
                      : '还差 ${progress.target - progress.completed} 次',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (progress.completed / progress.target).clamp(0.0, 1.0),
              semanticsLabel: '学期体锻进度',
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 12),
            Text(
              '请按健康云查询结果填写，进度仅保存在本机。',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 22),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth < 310 ||
                    MediaQuery.textScalerOf(context).scale(16) > 20;
                final width = compact
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 18,
                  children: [
                    SizedBox(
                      width: width,
                      child: _numberField(_completed, '已完成', 0),
                    ),
                    SizedBox(
                      width: width,
                      child: _numberField(_target, '学期目标', 1),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('保存进度'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dailyPeriods() {
    final today = DateTime.now();
    final progress = _progress;
    final checked = progress?.onDay(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const UiSectionTitle('TD 线每日参考时段（北京时间）'),
        Card(
          child: Column(
            children: [
              if (checked != null)
                ListTile(
                  title: Text('今日已记录 ${checked.length} 个时段'),
                  subtitle: const Text('勾选后自动保存在本机，次日清空。学期次数请单独核对。'),
                ),
              for (final period in TdPeriod.values)
                CheckboxListTile(
                  value: checked?.contains(period) ?? false,
                  title: Text(period.label),
                  subtitle: Text(period.hours),
                  onChanged: _saving || progress == null || _loading
                      ? null
                      : (_) => _persist(
                          progress.toggle(period, DateTime.now()),
                          daily: true,
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _midnight?.cancel();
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
            _dailyPeriods(),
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
