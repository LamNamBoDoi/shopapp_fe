import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class PaymentWebView extends StatefulWidget {
  final String url;
  final String successUrl;

  PaymentWebView({required this.url, required this.successUrl});

  @override
  _PaymentWebViewState createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  InAppWebViewController? _webViewController;
  double _progress = 0;

  void _handleSuccessUrl(Uri uri) {
    final appTransId = uri.queryParameters['apptransid'] ??
        uri.queryParameters['app_trans_id'] ??
        uri.queryParameters['appTransId'];
    final status = uri.queryParameters['status'];

    Get.back(result: {
      'result': 'checking',
      'appTransId': appTransId,
      'status': status,
      'rawUrl': uri.toString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        final leave = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text('Thoát thanh toán?'),
            content: Text('Nếu bạn thoát, giao dịch có thể chưa hoàn tất.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text('Ở lại')),
              TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text('Thoát')),
            ],
          ),
        );
        return leave ?? false;
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(Icons.arrow_back),
            onPressed: () {
              if (_webViewController != null) {
                _webViewController!.canGoBack().then((canGoBack) {
                  if (canGoBack) {
                    _webViewController!.goBack();
                  } else {
                    Get.back();
                  }
                });
              } else {
                Get.back();
              }
            },
          ),
          title: Text('Thanh toán'),
          actions: [
            IconButton(
              icon: Icon(Icons.refresh),
              onPressed: () => _webViewController?.reload(),
            ),
          ],
        ),
        body: Column(
          children: [
            _progress < 1.0
                ? LinearProgressIndicator(value: _progress)
                : SizedBox.shrink(),
            Expanded(
              child: InAppWebView(
                // url bắt đầu load
                initialUrlRequest: URLRequest(url: WebUri(widget.url)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  useHybridComposition: true,
                  supportZoom: false,
                  clearCache: true,
                ),
                onWebViewCreated: (controller) {
                  _webViewController = controller;
                },
                onLoadStart: (controller, url) {
                  if (url != null &&
                      url.toString().startsWith(widget.successUrl)) {
                    _handleSuccessUrl(url);
                  }
                },
                onLoadStop: (controller, url) async {
                  if (url != null &&
                      url.toString().startsWith(widget.successUrl)) {
                    _handleSuccessUrl(url);
                  }
                },
                onProgressChanged: (controller, progress) {
                  setState(() {
                    _progress = progress / 100;
                  });
                },
                shouldOverrideUrlLoading: (controller, navigationAction) async {
                  final uri = navigationAction.request.url;
                  if (uri != null &&
                      uri.toString().startsWith(widget.successUrl)) {
                    _handleSuccessUrl(uri);
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
                onCreateWindow: (controller, createWindowRequest) async {
                  // Nếu trang mở popup (target=_blank), tải url trong cùng webview
                  final url = createWindowRequest.request.url;
                  if (url != null) {
                    controller.loadUrl(urlRequest: URLRequest(url: url));
                  }
                  return true;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
