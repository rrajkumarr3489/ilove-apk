import 'package:flutter/material.dart';

import 'app_state.dart';
import 'bus/bus_widgets.dart';
import 'theme.dart';

/// Settings row: the person picks how big the text is, for the whole app.
class TextSizeRow extends StatelessWidget {
  const TextSizeRow({super.key});

  static const List<double> _scales = [0.9, 1.0, 1.15, 1.3];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final labels = [
          app.tr('Small', 'சிறியது'),
          app.tr('Normal', 'சாதாரணம்'),
          app.tr('Large', 'பெரியது'),
          app.tr('Extra large', 'மிகப் பெரியது'),
        ];
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.text_fields_rounded, color: kBlue),
                  const SizedBox(width: 16),
                  Expanded(child: Text(app.tr('Text size', 'எழுத்தின் அளவு'), style: ts(bs(15.5), weight: FontWeight.w700))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < _scales.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => app.setTextScale(_scales[i]),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: (app.textScale - _scales[i]).abs() < 0.01 ? kBlue : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // The "Aa" sample is drawn at its own size and ignores the app text size, so each button shows what it will look like.
                              MediaQuery(
                                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                                child: Text('Aa', style: ts(13 * _scales[i], weight: FontWeight.w800, color: (app.textScale - _scales[i]).abs() < 0.01 ? Colors.white : kInk)),
                              ),
                              const SizedBox(height: 2),
                              MediaQuery(
                                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                                child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, weight: FontWeight.w600, color: (app.textScale - _scales[i]).abs() < 0.01 ? Colors.white : kMuted)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
