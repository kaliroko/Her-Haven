/// 存储 / 相册权限检查
///
/// 每次启动 App 都检查一次：没拿到权限就弹窗提示，
/// 用户可以点「授予权限」直接申请；被永久拒绝时引导去系统设置。
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../device_info_helper.dart';

class StoragePermission {
  StoragePermission._();

  /// 按 Android 版本选择需要的权限：
  /// - Android 13+ ：READ_MEDIA_IMAGES / READ_MEDIA_VIDEO
  /// - Android 12 及以下：READ_EXTERNAL_STORAGE
  static Future<List<Permission>> _required() async {
    if (!Platform.isAndroid) return <Permission>[];
    final int sdk = await DeviceInfoHelper.getAndroidSdkInt();
    if (sdk >= 33) {
      return <Permission>[Permission.photos, Permission.videos];
    }
    return <Permission>[Permission.storage];
  }

  /// 是否已经全部拿到
  static Future<bool> isGranted() async {
    final List<Permission> list = await _required();
    for (final Permission p in list) {
      if (!await p.isGranted) return false;
    }
    return true;
  }

  /// 启动时调用：没权限就弹窗 —— 只有「授予权限」一个按钮，
  /// 不能取消、不能点外面关、不能按返回键关；必须授权才能继续。
  static Future<void> ensure(BuildContext context) async {
    while (true) {
      if (await isGranted()) return;
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const Text('需要存储权限'),
            content: const Text(
              '保存图片、读取相册（发动态、换头像等）需要访问存储空间。\n请授予权限后继续使用。',
            ),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('授予权限'),
              ),
            ],
          ),
        ),
      );

      if (!context.mounted) return;
      await _requestAndGuide(context);
    }
  }

  static Future<void> _requestAndGuide(BuildContext context) async {
    final List<Permission> list = await _required();

    bool allOk = true;
    for (final Permission p in list) {
      final PermissionStatus status = await p.request();
      if (!status.isGranted && !status.isLimited) allOk = false;
    }

    if (allOk) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('已获得存储权限')),
        );
      }
      return;
    }

    if (!context.mounted) return;
    // 没拿到 → 只能去系统设置开（没有取消按钮，也不能点外面关）
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('还需要存储权限'),
          content: const Text(
            '请在系统设置里手动开启：\n设置 → 应用 → 本应用 → 权限 → 存储 / 照片和视频。\n授权后才能继续使用。',
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await openAppSettings();
              },
              child: const Text('去设置'),
            ),
          ],
        ),
      ),
    );
  }
}
