part of '../../main.dart';

/// Weights of several animals on one page: a kg field per animal, saved one by
/// one so a refused animal does not stop the others.
class FarmBulkWeightPage extends StatefulWidget {
  const FarmBulkWeightPage({
    required this.scope,
    required this.animals,
    super.key,
  });
  final FarmScope scope;

  /// Rows with `id`, `name` and `tagNumber`.
  final List<Map<String, dynamic>> animals;

  @override
  State<FarmBulkWeightPage> createState() => _FarmBulkWeightPageState();
}

class _FarmBulkWeightPageState extends State<FarmBulkWeightPage> {
  late final Map<String, TextEditingController> fields = {
    for (final a in widget.animals)
      FarmJson.text(a['id']): TextEditingController(),
  };
  final done = <String>{};
  final failed = <String, String>{};
  final confirm = <String>{};
  bool saving = false;

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final copy = widget.scope.copy;
    setState(() {
      saving = true;
      failed.clear();
    });
    for (final entry in fields.entries) {
      final id = entry.key;
      if (done.contains(id)) continue;
      final kg = _feedNumber(entry.value.text);
      if (entry.value.text.trim().isEmpty) continue;
      if (kg == null || kg <= 0) {
        failed[id] = copy('সঠিক ওজন লিখুন (কেজি)', 'Enter a valid weight (kg)');
        continue;
      }
      try {
        await widget.scope.api.route('POST', '/animals/$id/weight', {
          'method': 'KNOWN',
          'weightKg': kg,
          if (confirm.contains(id)) 'acknowledgeJump': true,
        });
        done.add(id);
        confirm.remove(id);
      } catch (e) {
        if (e is ApiException && e.code == 'WEIGHT_JUMP') {
          // Only a second press, after reading this, counts as confirming.
          confirm.add(id);
          failed[id] = copy(
            'আগের ওজন থেকে অনেক তফাত। ঠিক থাকলে আবার সংরক্ষণ চাপুন।',
            'Far from the last weight. Press save again if it is right.',
          );
        } else {
          failed[id] = _farmFail(e, copy);
        }
      }
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (done.length == fields.length) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.scope.copy;
    final filled = fields.entries
        .where((e) => !done.contains(e.key) && e.value.text.trim().isNotEmpty)
        .length;
    return FarmScaffold(
      copy: copy,
      title: copy('ওজন একসাথে লিখুন', 'Enter weights together'),
      subtitle: copy(
        '${copy.digits('${widget.animals.length}')}টি প্রাণী · কেজিতে',
        '${widget.animals.length} animals · in kg',
      ),
      onBack: () => Navigator.of(context).pop(done.isNotEmpty),
      footer: FarmButton(
        label: saving
            ? copy('সংরক্ষণ হচ্ছে…', 'Saving…')
            : copy('সংরক্ষণ করুন', 'Save'),
        icon: Icons.check_circle_outline,
        onPressed: saving ? null : _save,
      ),
      children: [
        FarmNotice(
          copy(
            'যে প্রাণীর ওজন জানেন শুধু সেগুলোর ঘর পূরণ করুন, বাকিগুলো ফাঁকা রাখুন।',
            'Fill only the animals whose weight you know; leave the rest empty.',
          ),
          tone: FarmTone.info,
          icon: Icons.info_outline,
        ),
        const SizedBox(height: 12),
        for (final a in widget.animals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _row(a, copy),
          ),
        if (filled == 0) const SizedBox.shrink(),
      ],
    );
  }

  Widget _row(Map<String, dynamic> a, FarmCopy copy) {
    final id = FarmJson.text(a['id']);
    final tag = FarmJson.optional(a['tagNumber']);
    final saved = done.contains(id);
    return FarmCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FarmJson.text(a['name'], copy('নামহীন', 'Unnamed')),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: FarmPalette.ink,
                  ),
                ),
                if (tag != null)
                  Text(
                    tag,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: FarmPalette.muted,
                    ),
                  ),
                if (failed[id] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      failed[id]!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: FarmPalette.errorInk,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (saved)
            const Icon(Icons.check_circle, color: FarmPalette.primary)
          else
            SizedBox(
              width: 96,
              child: TextField(
                controller: fields[id],
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  suffixText: copy('কেজি', 'kg'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() => failed.remove(id)),
              ),
            ),
        ],
      ),
    );
  }
}
