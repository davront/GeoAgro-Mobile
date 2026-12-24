import 'package:agro_employee_public/src/core/utils/api_error_parser.dart';
import 'package:agro_employee_public/src/core/utils/dio_error_utils.dart';
import 'package:agro_employee_public/src/core/queue/upload_queue_service.dart';
import 'package:agro_employee_public/src/core/server/interceptors/token_interceptor.dart';
import 'package:agro_employee_public/src/data/model/response/api_response.dart';
import 'package:agro_employee_public/src/feature/tasks/vm/task_detail_vm.dart';
import 'package:agro_employee_public/src/feature/home/vm/home_page_vm.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _bad(int code, Object? data) {
  final req = RequestOptions(path: '/x');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: req, statusCode: code, data: data),
  );
}

/// (имя, тело, parse, parseFieldName, DioErrorUtils.message на 400).
/// Ожидания сверены со старыми копиями парсеров (api_error_parser,
/// dio_error_utils, task_detail_vm, upload_queue_service) до замены;
/// отличаются только форматы, которые копия не понимала (вложенный/
/// задвоенный error, non_field_errors/__all__ без префикса в Dio, список).
const _f = ApiErrorParser.fallbackMessage;
const _dio400 = "Yuborilgan maʼlumot notöğri.";
final _cases = <(String, Object?, String, String?, String)>[
  ('error: текст', {'error': 'Matn'}, 'Matn', null, 'Matn'),
  (
    'error: вложенный DRF',
    {
      'error': {
        'non_field_errors': ['Nested']
      }
    },
    'Nested',
    null,
    'Nested'
  ),
  (
    'error: дважды закодированный JSON',
    {'error': '{"non_field_errors": ["Double"]}'},
    'Double',
    null,
    'Double'
  ),
  (
    'error: дважды закодированный, поле',
    {'error': '{"types": ["T"]}'},
    'T',
    'types',
    'T'
  ),
  (
    'error: вложенное поле',
    {
      'error': {
        'plantation_type': ['X']
      }
    },
    'X',
    'plantation_type',
    'X'
  ),
  (
    'non_field_errors',
    {
      'non_field_errors': ['NFE']
    },
    'NFE',
    null,
    'NFE'
  ),
  (
    '__all__',
    {
      '__all__': ['Для данного типа нет подтипов']
    },
    'Для данного типа нет подтипов',
    null,
    'Для данного типа нет подтипов'
  ),
  ('message', {'message': 'Msg'}, 'Msg', null, 'Msg'),
  ('detail', {'detail': 'Kontur band'}, 'Kontur band', null, 'Kontur band'),
  (
    'subsidies — не подсветка поля',
    {
      'subsidies': ['Sub']
    },
    'Sub',
    null,
    'subsidies: Sub'
  ),
  (
    'ошибка поля',
    {
      'plantation_type': ['Bad type']
    },
    'Bad type',
    'plantation_type',
    'plantation_type: Bad type'
  ),
  (
    'несколько полей',
    {
      'status': ['S'],
      'comment': ['C']
    },
    'S',
    'status',
    'status: S; comment: C'
  ),
  ('поле строкой', {'name': 'Bad'}, 'Bad', 'name', 'name: Bad'),
  (
    'ErrorDetail объектом',
    {
      'non_field_errors': [
        {'string': 'ErrDetail', 'code': 'invalid'}
      ]
    },
    'ErrDetail',
    null,
    'ErrDetail'
  ),
  (
    'simplejwt',
    {'detail': 'Given token not valid', 'code': 'token_not_valid'},
    'Given token not valid',
    null,
    'Given token not valid'
  ),
  ('список', ['List err'], 'List err', null, 'List err'),
  ('plain text', 'Plain text', 'Plain text', null, 'Plain text'),
  ('HTML-страница', '<html><body>502</body></html>', _f, null, _dio400),
  ('пустой объект', <String, dynamic>{}, _f, null, _dio400),
  ('null', null, _f, null, _dio400),
  (
    'целевой формат {code, detail, fields}',
    {
      'code': 'validation_error',
      'detail': 'Umumiy',
      'fields': {
        'subsidies': ['Shartnoma']
      }
    },
    'Umumiy',
    'subsidies',
    'Umumiy'
  ),
];

void main() {
  group('все форматы', () {
    for (final (name, data, message, field, dio) in _cases) {
      test(name, () {
        expect(ApiErrorParser.parse(data), message);
        expect(ApiErrorParser.parseFieldName(data), field);
        expect(DioErrorUtils.message(_bad(400, data)), dio);
      });
    }
  });

  test('fallback и message без распознанного текста', () {
    expect(ApiErrorParser.parse({}, fallback: 'F'), 'F');
    expect(ApiErrorParser.message('<html>'), isNull);
  });

  test('fieldErrors: поля по порядку, служебные ключи пропущены', () {
    expect(
        ApiErrorParser.fieldErrors({
          'detail': 'x',
          'inn': ['Band'],
          'name': 'Bad',
          'phone_number': <String>[],
        }),
        {'inn': 'Band', 'name': 'Bad'});
    expect(
        ApiErrorParser.fieldErrors({
          'code': 'validation_error',
          'detail': 'x',
          'fields': {
            'inn': ['Band']
          },
          'name': ['ignored'],
        }),
        {'inn': 'Band'});
  });

  group('code читается первым', () {
    test('code', () {
      expect(ApiErrorParser.code({'code': 'forbidden'}), 'forbidden');
      expect(ApiErrorParser.code('{"code": "update_required"}'),
          'update_required');
      expect(ApiErrorParser.code({'detail': 'x'}), isNull);
      expect(ApiErrorParser.code('text'), isNull);
    });

    test('с code — detail важнее subsidies/message', () {
      final body = {
        'code': 'x',
        'detail': 'D',
        'subsidies': ['S'],
        'message': 'M',
      };
      expect(ApiErrorParser.parse(body), 'D');
      body.remove('code');
      expect(ApiErrorParser.parse(body), 'S');
    });
  });

  group('deleteOutcome: код/статус, затем текст', () {
    const forbidden = "Sizga ruxsat berilmagan";
    const already = "Bu plantatsiya allaqaçon öçirişga yuborilgan";
    const sent = "Öçiriş sörovi moderatsiyaga yuborildi";
    const failed = "Öçirişda xatolik yuz berdi";
    final cases = <(int, Object?, bool, String)>[
      // Код/статус.
      (403, {'detail': 'x'}, false, forbidden),
      (400, {'code': 'forbidden', 'detail': 'x'}, false, forbidden),
      (409, {'code': 'already_requested', 'detail': 'x'}, false, already),
      (202, null, true, sent),
      // Текст (как сейчас отвечает бэк).
      (200, {'detail': 'Ўчириш сўрови модерацияга юборилди'}, true, sent),
      (200, {'detail': 'Something'}, false, failed),
      (400, {'detail': 'You do not have permission'}, false, forbidden),
      (400, {'error': 'Сўров аллақачон юборилган'}, false, already),
      (400, {'error': 'Other'}, false, failed),
      (409, {'error': 'Other'}, false, failed),
      (400, 'Forbidden', false, forbidden),
      (200, 'success', true, "Plantatsiya muvaffaqiyatli öçirildi"),
      (200, null, false, failed),
    ];
    for (final (status, data, ok, message) in cases) {
      test('$status $data', () {
        final r = HomePageVm.deleteOutcome(status, data);
        expect((r.ok, r.message), (ok, message));
      });
    }
  });

  group('порядок ключей — у каждого места прежний', () {
    const md = {'message': 'M', 'detail': 'D'};
    const ed = {'error': 'E', 'detail': 'D'};
    const en = {
      'error': 'E',
      'non_field_errors': ['N']
    };
    test('формы (parse)', () {
      expect(ApiErrorParser.parse(md), 'M');
      expect(ApiErrorParser.parse(ed), 'E');
      expect(ApiErrorParser.parse(en), 'N');
    });
    test('Dio', () {
      expect(DioErrorUtils.message(_bad(400, md)), 'D');
      expect(DioErrorUtils.message(_bad(400, ed)), 'D');
      expect(DioErrorUtils.message(_bad(400, en)), 'E');
    });
    test('задачи', () {
      expect(taskErrorMessage(md), 'D');
      expect(taskErrorMessage(ed), 'D');
      expect(taskErrorMessage(en), 'E');
    });
    test('очередь', () {
      String q(Object data) => UploadQueueService.extractError(
          ApiResponse(statusCode: 400, data: data));
      expect(q(md), 'M');
      expect(q(ed), 'D');
      expect(q(en), 'E');
    });
  });

  test('очередь: тело 5xx не попадает на экран', () {
    expect(
        UploadQueueService.extractError(
            ApiResponse(statusCode: 502, data: {'detail': 'db at 10.0.0.5'})),
        'Serverda xatolik yuz berdi.');
  });

  test('задачи: длинный сырой текст не показываем', () {
    expect(taskErrorMessage('x' * 201), isNull);
    expect(taskErrorMessage('Qisqa'), 'Qisqa');
  });

  test('элемент списка не строка и не ErrorDetail — не текст', () {
    const body = {
      'sub_areas': [
        {
          'area': ['required']
        }
      ]
    };
    expect(ApiErrorParser.parse(body), ApiErrorParser.fallbackMessage);
    expect(ApiErrorParser.fieldErrors(body), isEmpty);
  });

  test('fieldErrors: пустой вложенный error — берём верхний уровень', () {
    const body = {
      'error': {
        'non_field_errors': ['x']
      },
      'plantation_type': ['P'],
    };
    expect(ApiErrorParser.parseFieldName(body), 'plantation_type');
  });

  group('TokenInterceptor.decide', () {
    const none = TokenSignal.none,
        update = TokenSignal.update,
        logout = TokenSignal.logout;
    final cases = <(String, int?, Object?, bool, TokenSignal)>[
      (
        '403 + token_not_valid в ответе',
        403,
        {'code': 'token_not_valid', 'detail': 'Given token not valid'},
        false,
        none
      ),
      (
        'фраза только в ошибке поля',
        400,
        {
          'comment': ['please login again']
        },
        false,
        none
      ),
      ('426 без тела', 426, null, false, update),
      ('update_required', 400, {'code': 'update_required'}, false, update),
      (
        '400 + фраза обновления',
        400,
        {'detail': 'Мобил иловани янгилаш керак'},
        false,
        update
      ),
      (
        '403 + фраза обновления',
        403,
        {'detail': 'Мобил иловани янгилаш керак'},
        false,
        none
      ),
      (
        'password_changed в ответе',
        400,
        {'code': 'password_changed'},
        false,
        logout
      ),
      ('фраза перевхода', 400, {'detail': 'Пароль был изменён'}, false, logout),
      ('фраза в HTML', 400, '<p>Please login</p>', false, logout),
      ('2xx с фразой', 200, {'detail': 'login again'}, false, none),
      (
        '401 password_changed (onError)',
        401,
        {'code': 'password_changed'},
        true,
        logout
      ),
      (
        '403 token_not_valid (onError)',
        403,
        {'code': 'token_not_valid'},
        true,
        logout
      ),
      (
        '403 фраза токена (onError)',
        403,
        {'detail': 'Token is invalid'},
        true,
        logout
      ),
      ('500 (onError)', 500, {'detail': 'x'}, true, none),
    ];
    for (final (name, status, data, fromError, expected) in cases) {
      test(name, () {
        expect(TokenInterceptor.decide(status, data, fromError: fromError),
            expected);
      });
    }
  });

  group('forPeople', () {
    test('текст бэка для людей — показываем', () {
      expect(ApiErrorParser.forPeople({'detail': 'Bu fermer boşqa tumanga tegişli'}),
          'Bu fermer boşqa tumanga tegişli');
    });
    test('стандартные английские тексты DRF — null', () {
      expect(ApiErrorParser.forPeople({'detail': 'No Farmer matches the given query.'}), isNull);
      expect(ApiErrorParser.forPeople({'detail': 'Not found.'}), isNull);
      expect(ApiErrorParser.forPeople({'detail': 'You do not have permission to perform this action.'}), isNull);
    });
    test('тексты simplejwt про токен — null', () {
      for (final d in [
        'Given token not valid for any token type',
        'Token is invalid or expired',
        'Authentication credentials were not provided.',
      ]) {
        expect(ApiErrorParser.forPeople({'detail': d}), isNull, reason: d);
      }
    });
    test('пусто / не map — null', () {
      expect(ApiErrorParser.forPeople(null), isNull);
      expect(ApiErrorParser.forPeople({'detail': '  '}), isNull);
    });
  });
}
