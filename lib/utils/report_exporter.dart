import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/drive_session.dart';
import '../models/enums.dart';
import 'format_time.dart';

/// Port of `src/utils/reportExporter.ts`.

/// Builds the self-contained HTML report for a session (numbers only — no
/// camera data is ever part of it). Pure function, unit-tested.
String buildReportHtml(DriveSession session) {
  final eventRows = session.events.map((e) {
    final cls = e.type == EventType.fatigue ? 'danger' : 'warning';
    return '''
      <tr>
        <td>${formatTimestamp(e.timestamp)}</td>
        <td class="$cls">${e.type.wire}</td>
        <td>${e.earValue.toStringAsFixed(3)}</td>
        <td>${formatPercentage(e.perclosValue)}</td>
        <td>${formatDuration(e.durationMs)}</td>
      </tr>''';
  }).join();

  final riskClass = session.riskScore > 60
      ? 'high'
      : session.riskScore > 30
          ? 'mid'
          : 'low';
  final riskColor = session.riskScore > 60
      ? '#FF2D2D'
      : session.riskScore > 30
          ? '#FFAA00'
          : '#00FF88';

  final drowsyCount =
      session.events.where((e) => e.type == EventType.drowsy).length;
  final fatigueCount =
      session.events.where((e) => e.type == EventType.fatigue).length;

  return '''<!doctype html>
  <html><head><meta charset="utf-8" /><title>DriverGuard Report</title>
  <style>
    body { font-family: 'Courier New', monospace; background:#0D0F14; color:#E6EBF2; padding:24px; }
    h1 { color:#00FF88; letter-spacing:2px; }
    h2 { color:#FFAA00; letter-spacing:1.5px; border-bottom:1px solid #1F2530; padding-bottom:6px; }
    .grid { display:grid; grid-template-columns:repeat(2,1fr); gap:12px; margin:20px 0; }
    .stat { background:#161A22; padding:14px; border-left:3px solid #00FF88; }
    .stat .label { color:#8A93A6; font-size:11px; letter-spacing:1px; }
    .stat .value { color:#E6EBF2; font-size:22px; font-weight:700; margin-top:4px; }
    table { width:100%; border-collapse:collapse; margin-top:12px; }
    th, td { padding:8px; text-align:left; border-bottom:1px solid #1F2530; font-size:12px; }
    th { color:#8A93A6; letter-spacing:1px; font-weight:400; }
    .danger { color:#FF2D2D; }
    .warning { color:#FFAA00; }
    .risk-$riskClass { color: $riskColor; }
  </style></head><body>
    <h1>DRIVERGUARD :: SESSION REPORT</h1>
    <p>Session ID: ${session.id}<br/>Started: ${formatTimestamp(session.startedAt)}<br/>Duration: ${formatDuration(session.durationMs)}</p>

    <h2>SUMMARY</h2>
    <div class="grid">
      <div class="stat"><div class="label">RISK SCORE</div><div class="value risk-$riskClass">${session.riskScore} / 100</div></div>
      <div class="stat"><div class="label">TOTAL EVENTS</div><div class="value">${session.events.length}</div></div>
      <div class="stat"><div class="label">AVG BLINK RATE</div><div class="value">${session.averageBlinkRate.toStringAsFixed(1)} bpm</div></div>
      <div class="stat"><div class="label">AVG EAR</div><div class="value">${session.averageEar.toStringAsFixed(3)}</div></div>
      <div class="stat"><div class="label">MAX PERCLOS</div><div class="value">${formatPercentage(session.maxPerclos)}</div></div>
      <div class="stat"><div class="label">DROWSY / FATIGUE</div><div class="value">$drowsyCount / $fatigueCount</div></div>
    </div>

    <h2>EVENT LOG</h2>
    <table>
      <thead><tr><th>TIMESTAMP</th><th>TYPE</th><th>EAR</th><th>PERCLOS</th><th>DURATION</th></tr></thead>
      <tbody>${eventRows.isEmpty ? '<tr><td colspan="5">No events recorded.</td></tr>' : eventRows}</tbody>
    </table>
  </body></html>''';
}

/// Writes the report to the temp directory, then opens the OS share sheet.
Future<void> exportSessionReport(DriveSession session) async {
  final html = buildReportHtml(session);
  final dir = await getTemporaryDirectory();
  final file = File(
    '${dir.path}${Platform.pathSeparator}driverguard_report_${session.id}.html',
  );
  await file.writeAsString(html, encoding: utf8, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/html')],
      title: 'DriverGuard Session Report',
      subject: 'DriverGuard Session Report',
    ),
  );
}
