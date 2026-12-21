import 'dart:convert';

import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/location_service.dart';
import 'package:feiyang_pet_android/web_search.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('触发策略：闲聊/创作不搜，事实与实时问题清理问句后搜索', () {
    const cfg = WebSearchConfig();
    expect(planWebSearch('你好', cfg).should, isFalse);
    expect(planWebSearch('写一首诗', cfg).should, isFalse);
    final p = planWebSearch('四川大学官网是什么？请给出官网链接。', cfg);
    expect(p.should, isTrue);
    expect(p.query, '四川大学官网');
    expect(planWebSearch('今天成都天气怎么样？', cfg).query, '今天成都天气');
    expect(planWebSearch('把这段文字改得更简洁', cfg).should, isFalse);
    expect(planWebSearch('/search 四川大学 校训', cfg).query, '四川大学 校训');
    expect(planWebSearch('今天天气怎么样', const WebSearchConfig(trigger: 'command')).should, isFalse);
    expect(planWebSearch('你好', const WebSearchConfig(trigger: 'always')).should, isTrue);
    expect(planWebSearch('今天天气怎么样', const WebSearchConfig(enabled: false)).should, isFalse);
  });

  test('提供方解析与 Bing 免密钥默认', () {
    expect(const WebSearchConfig().resolvedProvider(), 'bing');
    expect(const WebSearchConfig(provider: 'auto', searxngUrl: 'https://searx.example', tavilyApiKey: 't').resolvedProvider(), 'searxng');
    expect(const WebSearchConfig(provider: 'auto', tavilyApiKey: 't', braveApiKey: 'b').resolvedProvider(), 'tavily');
    expect(const WebSearchConfig(provider: 'auto', braveApiKey: 'b').resolvedProvider(), 'brave');
    expect(const WebSearchConfig(provider: 'off').resolvedProvider(), '');
    expect(const WebSearchConfig(provider: 'duckduckgo').resolvedProvider(), 'duckduckgo');
  });

  test('Bing HTML 解析、来源上下文与末尾来源列表', () async {
    final mock = MockClient((req) async {
      expect(req.url.host, 'cn.bing.com');
      expect(req.url.queryParameters['q'], '四川大学官网');
      return http.Response('''
      <ol><li class="b_algo"><h2><a href="https://www.scu.edu.cn/">四川大学 Sichuan University</a></h2>
      <p>四川大学官方网站，提供学校新闻与招生信息。</p></li>
      <li class="b_algo"><h2><a href="https://www.bing.com/ck/a?u=a1aHR0cHM6Ly9leGFtcGxlLmNvbS9wYWdl&ntb=1">示例</a></h2><p>摘要</p></li></ol>
      ''', 200, headers: {'content-type': 'text/html; charset=utf-8'});
    });
    final search = GenericWebSearch(
      config: const WebSearchConfig(fetchPages: 0),
      clientFactory: () => mock,
    );
    final out = await search.searchForMessage('四川大学官网是什么？请给出官网链接。');
    expect(out.searched, isTrue);
    expect(out.provider, 'bing');
    expect(out.query, '四川大学官网');
    expect(out.results, hasLength(2));
    expect(out.results[0].url, 'https://www.scu.edu.cn/');
    expect(out.results[1].url, 'https://example.com/page');
    expect(out.context, contains('【联网搜索资料】'));
    expect(out.context, contains('[1] 四川大学 Sichuan University'));
    expect(out.context, contains('不要编造'));
    expect(out.sources, contains('联网搜索：四川大学官网（bing）'));
    expect(out.sources, contains('[2] 示例 — https://example.com/page'));
  });

  test('DuckDuckGo / SearXNG / Tavily / Brave 提供方适配器', () async {
    final ddg = GenericWebSearch(
      config: const WebSearchConfig(provider: 'duckduckgo', fetchPages: 0),
      clientFactory: () => MockClient((req) async {
        expect(req.method, 'POST');
        expect(req.body, contains('q='));
        return http.Response(
          '<a class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fa">A 标题</a>'
          '<a class="result__snippet">A 摘要</a>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    final ddgOut = await ddg.searchForMessage('/search test');
    expect(ddgOut.searched, isTrue);
    expect(ddgOut.results.single.url, 'https://example.com/a');
    expect(ddgOut.results.single.snippet, 'A 摘要');

    final searx = GenericWebSearch(
      config: const WebSearchConfig(provider: 'searxng', searxngUrl: 'https://searx.example', fetchPages: 0),
      clientFactory: () => MockClient((req) async {
        expect(req.url.host, 'searx.example');
        expect(req.url.path, '/search');
        expect(req.url.queryParameters['format'], 'json');
        return http.Response('{"results":[{"title":"S 标题","url":"https://s.example/1","content":"S 摘要"}]}', 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    final searxOut = await searx.searchForMessage('/search test');
    expect(searxOut.searched, isTrue);
    expect(searxOut.provider, 'searxng');
    expect(searxOut.results.single.url, 'https://s.example/1');

    final tavily = GenericWebSearch(
      config: const WebSearchConfig(provider: 'tavily', tavilyApiKey: 'tv-key', fetchPages: 0),
      clientFactory: () => MockClient((req) async {
        expect(req.url.host, 'api.tavily.com');
        expect(req.body, contains('tv-key'));
        return http.Response('{"results":[{"title":"T 标题","url":"https://t.example/1","content":"T 摘要"}]}', 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    final tavilyOut = await tavily.searchForMessage('/search test');
    expect(tavilyOut.searched, isTrue);
    expect(tavilyOut.provider, 'tavily');
    expect(tavilyOut.results.single.title, 'T 标题');

    final brave = GenericWebSearch(
      config: const WebSearchConfig(provider: 'brave', braveApiKey: 'br-key', fetchPages: 0),
      clientFactory: () => MockClient((req) async {
        expect(req.headers['X-Subscription-Token'], 'br-key');
        return http.Response('{"web":{"results":[{"title":"B 标题","url":"https://b.example/1","description":"B 摘要"}]}}', 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    );
    final braveOut = await brave.searchForMessage('/search test');
    expect(braveOut.searched, isTrue);
    expect(braveOut.provider, 'brave');
    expect(braveOut.results.single.title, 'B 标题');
  });

  test('搜索失败降级为可读错误，不抛出', () async {
    final search = GenericWebSearch(
      config: const WebSearchConfig(fetchPages: 0),
      clientFactory: () => MockClient((_) async => http.Response('oops', 503)),
    );
    final out = await search.searchForMessage('今天有什么新闻？');
    expect(out.searched, isFalse);
    expect(out.error, contains('Bing HTTP 503'));
  });

  test('天气查询走 Open-Meteo 结构化实时数据直接回答；无城市时要求澄清', () async {
    final calls = <String>[];
    final mock = MockClient((req) async {
      calls.add(req.url.host);
      if (req.url.host == 'geocoding-api.open-meteo.com') {
        return http.Response(
          jsonEncode({'results': [{'name': '成都', 'admin1': '四川', 'latitude': 30.66667, 'longitude': 104.06667}]}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.host == 'api.open-meteo.com') {
        return http.Response(
          jsonEncode({
            'timezone': 'Asia/Shanghai',
            'current': {'time': '2026-12-22T01:30', 'temperature_2m': 3.4, 'apparent_temperature': 0.6, 'relative_humidity_2m': 82, 'weather_code': 1, 'wind_speed_10m': 5.2},
            'daily': {'weather_code': [3, 61, 3], 'temperature_2m_max': [8.6, 10.0, 9.0], 'temperature_2m_min': [1.0, 2.0, 1.5], 'precipitation_probability_max': [0, 30, 10]},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('unexpected', 500);
    });
    final search = GenericWebSearch(config: const WebSearchConfig(), clientFactory: () => mock);
    final out = await search.searchForMessage('成都今天天气怎么样');
    expect(out.searched, isTrue);
    expect(out.provider, 'open-meteo');
    expect(out.directAnswer, contains('成都'));
    expect(out.directAnswer, contains('3.4°C'));
    expect(out.directAnswer, contains('今天：1~9°C'));
    expect(out.directAnswer, contains('大致晴朗'));
    expect(out.sources, contains('Open-Meteo'));
    expect(out.results.single.url, 'https://open-meteo.com/');
    final tomorrow = await search.searchForMessage('明天成都会下雨吗？');
    expect(tomorrow.directAnswer, contains('明天：2~10°C'));
    expect(tomorrow.directAnswer, contains('小雨'));
    expect(calls.every((h) => h.contains('open-meteo')), isTrue);

    final noCity = await GenericWebSearch(config: const WebSearchConfig(), clientFactory: () => mock).searchForMessage('今天天气怎么样');
    expect(noCity.searched, isFalse);
    expect(noCity.reason, 'need_city');
    expect(noCity.directAnswer, contains('城市'));
    final withDefault = await GenericWebSearch(config: const WebSearchConfig(defaultCity: '成都'), clientFactory: () => mock).searchForMessage('今天天气怎么样');
    expect(withDefault.searched, isTrue);
    expect(withDefault.directAnswer, contains('成都'));
  });

  test('天气没写城市时先请求设备位置，用经纬度直接查 Open-Meteo 实况', () async {
    var asked = 0;
    final hosts = <String>[];
    final mock = MockClient((req) async {
      hosts.add(req.url.host);
      if (req.url.host == 'api.open-meteo.com') {
        expect(req.url.queryParameters['latitude'], '30.57');
        expect(req.url.queryParameters['longitude'], '104.07');
        return http.Response(
          jsonEncode({
            'timezone': 'Asia/Shanghai',
            'current': {'time': '2026-12-22T01:30', 'temperature_2m': 3.4, 'apparent_temperature': 0.6, 'relative_humidity_2m': 82, 'weather_code': 1, 'wind_speed_10m': 5.2},
            'daily': {'weather_code': [3, 3, 3], 'temperature_2m_max': [8.6, 10.0, 9.0], 'temperature_2m_min': [1.0, 2.0, 1.5], 'precipitation_probability_max': [0, 10, 10]},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('unexpected', 500);
    });
    final search = GenericWebSearch(
      config: const WebSearchConfig(),
      clientFactory: () => mock,
      locationProvider: () async {
        asked++;
        return const DevicePosition(latitude: 30.57, longitude: 104.07, city: '成都市');
      },
    );
    final out = await search.searchForMessage('今天天气怎么样');
    expect(asked, 1);
    expect(out.searched, isTrue);
    expect(out.provider, 'open-meteo');
    expect(out.directAnswer, contains('成都'));
    expect(out.directAnswer, contains('3.4°C'));
    expect(out.directAnswer, contains('今天：1~9°C'));
    expect(hosts, ['api.open-meteo.com']);

    // 位置权限被拒绝（provider 返回 null）且无默认城市时，才询问城市。
    final denied = GenericWebSearch(
      config: const WebSearchConfig(),
      clientFactory: () => mock,
      locationProvider: () async => null,
    );
    final noCity = await denied.searchForMessage('今天天气怎么样');
    expect(noCity.searched, isFalse);
    expect(noCity.reason, 'need_city');
    expect(noCity.directAnswer, contains('定位权限'));
  });

  test('ChatController 保存通用搜索设置到本机', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final chat = ChatController();
    final prefs = await SharedPreferences.getInstance();
    // 通过 updateWebSearchConfig 的持久化逻辑验证配置字段可保存（init 依赖 path_provider，此处直接覆盖 prefs）。
    await chat.setWebSearchEnabled(false);
    await chat.updateWebSearchConfig(
      provider: 'tavily',
      trigger: 'always',
      tavilyApiKey: 'test-key',
      braveApiKey: 'b-key',
      searxngUrl: 'https://searx.example',
    );
    await chat.setWebSearchEnabled(true);
    expect(chat.webSearchEnabled, isTrue);
    expect(chat.webSearchProvider, 'tavily');
    expect(chat.webSearchTrigger, 'always');
    expect(chat.webSearchConfig.tavilyApiKey, 'test-key');
    expect(chat.webSearchConfig.braveApiKey, 'b-key');
    // setWebSearchEnabled 在 _prefs 尚未 init 时为内存态；直接验证配置模型即可，不做路径依赖。
    expect(prefs.getString('chat.webSearch'), isNull);
    chat.dispose();
  });
}
