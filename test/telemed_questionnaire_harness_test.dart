import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/main.dart' as app;
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telemed_mobile/telemed_mobile.dart';

class _HarnessStore implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'harness-token';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class _HarnessApi {
  _HarnessApi()
    : api = AuthApi(
        baseUrl: 'http://harness',
        storage: _HarnessStore(),
        transport: _transport,
      );
  final AuthApi api;

  static Future<dynamic> _transport(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? token,
  ) async {
    if (path == '/animals') {
      return {
        'ok': true,
        'data': {
          'animals': [
            {
              'id': 'animal-1',
              'name': 'লালি',
              'species': {'code': 'COW', 'labelBn': 'গাভী', 'labelEn': 'Cow'},
              'breed': {'labelBn': 'ক্রস', 'labelEn': 'Cross'},
              'ageMonths': 48,
            },
            {
              'id': 'animal-2',
              'name': 'কালা',
              'species': {'code': 'GOAT', 'labelBn': 'ছাগল', 'labelEn': 'Goat'},
              'breed': null,
              'ageMonths': 18,
            },
          ],
        },
      };
    }
    if (path.endsWith('/animal-catalog')) {
      return {
        'species': [
          for (final row in const [
            ('COW', 'গরু'),
            ('BUFFALO', 'মহিষ'),
            ('GOAT', 'ছাগল'),
            ('SHEEP', 'ভেড়া'),
            ('CHICKEN', 'মুরগি'),
            ('DOG', 'কুকুর'),
          ])
            {'code': row.$1, 'label': row.$2},
        ],
      };
    }
    if (path.contains('/question-plan')) {
      return {
        'categories': [
          {
            'title': 'জ্বর ও সাধারণ অবস্থা',
            'questions': [
              {
                'code': 'fever',
                'text': 'গা গরম বা জ্বর আছে কি?',
                'type': 'single',
              },
              {
                'code': 'temp',
                'text': 'থার্মোমিটারে তাপমাত্রা কত?',
                'type': 'number',
              },
              {
                'code': 'behavior',
                'text': 'প্রাণীটি কেমন আচরণ করছে?',
                'type': 'single',
              },
            ],
          },
          {
            'title': 'খাওয়া ও পানি',
            'questions': [
              {'code': 'eating', 'text': 'খাবার খাচ্ছে কি?', 'type': 'single'},
              {
                'code': 'ruminating',
                'text': 'জাবর কাটছে কি?',
                'type': 'single',
              },
              {'code': 'water', 'text': 'পানি খাচ্ছে কি?', 'type': 'single'},
              {
                'code': 'feed',
                'text': 'সাধারণত কী কী খাবার দেওয়া হয়?',
                'type': 'multi',
              },
            ],
          },
          {'title': 'দুধ ও ওলান', 'questions': []},
        ],
        'sets': [
          {
            'title': 'জ্বর',
            'itemCodes': ['fever', 'temp', 'behavior'],
          },
          {
            'title': 'পেটের সমস্যা',
            'itemCodes': ['eating', 'ruminating', 'water'],
          },
        ],
      };
    }
    if (path.endsWith('/instant/species')) {
      return {
        'species': [
          for (final row in const [
            ('COW', 'গরু', 'Cow'),
            ('BUFFALO', 'মহিষ', 'Buffalo'),
            ('GOAT', 'ছাগল', 'Goat'),
            ('SHEEP', 'ভেড়া', 'Sheep'),
            ('CHICKEN', 'মুরগি', 'Chicken'),
            ('DUCK', 'হাঁস', 'Duck'),
            ('PIGEON', 'কবুতর', 'Pigeon'),
            ('DOG', 'কুকুর', 'Dog'),
            ('CAT', 'বিড়াল', 'Cat'),
          ])
            {'code': row.$1, 'labelBn': row.$2, 'labelEn': row.$3},
        ],
      };
    }
    if (path.endsWith('/instant/wallet')) {
      return {'balanceBdt': 1000};
    }
    if (path.startsWith('/api/telemed/chat/sessions')) {
      return {
        'sessions': [
          for (final (i, name, type, text, status, unread) in [
            (0, 'ডা. আরিফ হোসেন', 'RX', '{"version": 2}', 'IN_PROGRESS', 2),
            (1, 'ডা. ফারহানা আক্তার', 'CALL', 'Video call', 'SCHEDULED', 0),
            (2, 'ডা. রহিম উদ্দিন', 'FORM', '{}', 'IN_PROGRESS', 1),
            (
              5,
              'ডা. সুমন দাস',
              'TEXT',
              'ধন্যবাদ, ওষুধ চালিয়ে যান',
              'COMPLETED',
              0,
            ),
            (9, 'ডা. নাসরিন সুলতানা', 'IMAGE', '', 'COMPLETED', 0),
          ])
            {
              'consultationId': 'c$i',
              'peerName': name,
              'consultationStatus': status,
              'unread': unread,
              'lastMessage': {
                'type': type,
                'text': text,
                'createdAt': DateTime.now()
                    .subtract(Duration(days: i))
                    .toIso8601String(),
              },
            },
        ],
      };
    }
    if (path == '/api/telemed/chat/inbox') {
      return {'conversations': []};
    }
    if (path == '/api/telemed/direct/threads') {
      return {'threads': []};
    }
    if (path.endsWith('/instant/consultations/waiting-1')) {
      return {
        'status': 'AWAITING_DOCTOR',
        'respondBy': DateTime.now()
            .add(const Duration(seconds: 205))
            .toIso8601String(),
      };
    }
    if ((path.contains('/service/consult-rx') ||
            path.contains('/service/consult-q11')) &&
        path.endsWith('/patient-summary')) {
      return {
        'sample': path.contains('consult-q11'),
        'ownerName': 'রহিমা বেগম',
        'animal': {
          'name': 'লালি',
          'species': {'labelBn': 'গরু', 'labelEn': 'Cow'},
          'breed': {'labelBn': 'ক্রস', 'labelEn': 'Cross'},
          'sex': 'FEMALE',
          'dateOfBirth': '${DateTime.now().year - 4}-01-01',
          'weightKg': '350',
          'lastVaccination': {'name': 'টিকা', 'date': '৩ মাস আগে'},
        },
        'intake': {'problem': 'জ্বর', 'animalType': 'গরু'},
        'answers': {'temperature_c': 40, 'breed': 'ক্রস'},
      };
    }
    if (path.contains('/service/consult-rx') &&
        path.endsWith('/prescription-draft') &&
        !path.contains('consult-rx/')) {
      return {
        'draft': {
          'followUpDays': 5,
          'chatWindowHours': 24,
          'data': {
            'patient': {
              'ownerName': 'রহিমা বেগম',
              'animalName': 'লালি',
              'species': 'গরু',
              'breed': 'ক্রস',
              'sex': 'FEMALE',
              'ageText': '৪ বছর',
            },
            'vitals': {
              'temperatureC': 40,
              'pulse': 72,
              'respiration': 28,
              'weightKg': 350,
            },
            'history': {
              'complaint': 'গতকাল থেকে খাচ্ছে না, জ্বর, দুধ কমেছে। ২ মাস আগে কৃমিনাশক দেওয়া।',
              'vaccination': [],
              'deworming': [],
            },
            'clinicalSigns': ['জ্বর', 'ক্ষুধামান্দ্য', 'ওলান ফোলা'],
            'diagnosis': {
              'tentative': ['ওলান প্রদাহ'],
              'confirmed': [],
            },
            'tests': [],
            'medicines': [
              if (path.contains('consult-rx3') || path.contains('consult-rx4'))
                {
                  'name': 'ওষুধ ক',
                  'form': 'ইনজেকশন',
                  'dose': path.contains('consult-rx4')
                      ? 'নির্ধারিত মাত্রা'
                      : '',
                  'route': 'IM',
                  'frequency': 'দিনে ১',
                  'durationDays': 3,
                },
            ],
            if (path.contains('consult-rx3') || path.contains('consult-rx4'))
              'advice': 'পর্যাপ্ত পানি ও নরম খাবার দিন।',
          },
        },
      };
    }
    if (path.endsWith('/clinical-terms')) {
      return {
        'signs': [
          for (final s in [
            'জ্বর',
            'ক্ষুধামান্দ্য',
            'ওলান ফোলা',
            'শ্বাসকষ্ট',
            'খোঁড়ানো',
          ])
            {'label': s},
        ],
        'tests': [
          for (final s in ['CMT', 'রক্ত']) {'label': s},
        ],
      };
    }
    if (path.contains('/medicine-search')) {
      return {
        'items': [
          {
            'id': 'med1',
            'name': 'ওষুধ ক',
            'generic': 'জেনেরিক ক',
            'form': 'ইনজেকশন',
            'prescriptionRequired': true,
            'withdrawalMilkDays': 5,
          },
          {
            'id': 'med2',
            'name': 'ওষুধ ক২',
            'generic': 'জেনেরিক ক',
            'withdrawalMeatDays': 7,
          },
        ],
      };
    }
    if (path.endsWith('/prescription-draft')) {
      return {'draft': null};
    }
    if (path.endsWith('/service/consult-d04/patient-summary')) {
      return {
        'ownerName': 'রহিমা বেগম',
        'animal': {
          'name': 'লালি',
          'species': {'labelBn': 'গরু', 'labelEn': 'Cow'},
          'breed': {'labelBn': 'ক্রস', 'labelEn': 'Cross'},
          'dateOfBirth': '${DateTime.now().year - 4}-01-01',
          'weightKg': '৩৫০',
          'lastVaccination': {'name': 'টিকা', 'date': '2026-08-20'},
        },
        'forms': [
          {
            'title': 'প্রশ্নপত্র',
            'items': [
              {'q': 'কতদিন ধরে সমস্যা?', 'a': '১–২ দিন'},
              {'q': 'তাপমাত্রা (°F)', 'a': '১০৪'},
              {'q': 'লক্ষণ', 'a': 'খাচ্ছে না, দুধ কমেছে'},
              {'q': 'শেষ ওষুধ', 'a': 'দেওয়া হয়নি'},
            ],
          },
        ],
        'previous': [],
      };
    }
    if (path.endsWith('/patient-summary')) {
      return {
        'sample': path.contains('consult-q11'),
        'ownerName': 'রহিম',
        'intake': {'animalType': 'গরু', 'problem': 'জ্বর'},
        'answers': {
          'animal_name': 'লালি',
          'breed': 'ক্রস',
          'age': '৪৮ মাস',
          'weight_kg': 350,
          'temperature_c': 40,
        },
      };
    }
    if (path.endsWith('/service/consult-d03/state')) {
      return {
        'latestPrescription': {'id': 'rx1', 'version': 1},
        'canComplete': true,
      };
    }
    if (path.endsWith('/service/consult-u06/state')) {
      return {
        'closesAt': DateTime.now()
            .add(const Duration(hours: 18, minutes: 20))
            .toIso8601String(),
        'latestPrescription': {'id': 'rx1', 'version': 2},
      };
    }
    if (path.endsWith('/prescriptions/rx1')) {
      return {
        'id': 'rx1',
        'version': 2,
        'doctorName': 'ডা. আরিফ হোসেন',
        'submittedAt': '2026-12-20T10:00:00Z',
        'followUpDays': 5,
        'data': {
          'patient': {
            'animalName': 'লালি',
            'species': 'গাভী',
            'breed': 'ক্রস',
            'ageText': '৪ বছর',
          },
          'vitals': {'weightKg': 350},
          'diagnosis': {
            'tentative': ['ওলান প্রদাহ'],
            'confirmed': [],
          },
          'medicines': [
            {
              'name': 'ওষুধ ক (নমুনা)',
              'form': 'ইনজেকশন',
              'frequency': 'দিনে ১ বার',
              'durationDays': 3,
              'catalogMedicineId': 'med1',
            },
            {
              'name': 'ওষুধ খ (নমুনা)',
              'route': 'মুখে',
              'frequency': 'দিনে ২ বার',
              'durationDays': 5,
              'catalogMedicineId': 'med2',
            },
          ],
          'advice': 'পর্যাপ্ত পানি ও নরম খাবার দিন।',
        },
      };
    }
    if (path.endsWith('/medicine/med1')) {
      return {'prescriptionRequired': true, 'withdrawalMilkDays': 3};
    }
    if (path.endsWith('/medicine/med2')) {
      return {'withdrawalMeatDays': 5};
    }
    if (path.endsWith('/q-doctor-form')) {
      return {
        'id': 'q-doctor-form',
        'title': 'জ্বর ও সাধারণ অবস্থা',
        'status': 'ANSWERED',
        'role': 'DOCTOR',
        'sample': true,
        'questions': [
          {
            'id': 'a',
            'type': 'number',
            'text': 'তাপমাত্রা',
            'unit': '°ফা',
            'categoryTitle': 'জ্বর ও সাধারণ অবস্থা',
            'flags': {'above': 103},
          },
          {
            'id': 'b',
            'type': 'single',
            'text': 'কত দিন ধরে অসুস্থ?',
            'categoryTitle': 'জ্বর ও সাধারণ অবস্থা',
          },
          {
            'id': 'c',
            'type': 'single',
            'text': 'আচরণ',
            'categoryTitle': 'জ্বর ও সাধারণ অবস্থা',
          },
          {
            'id': 'd',
            'type': 'single',
            'text': 'খাবার খাচ্ছে কি?',
            'categoryTitle': 'খাওয়া ও পানি',
            'flags': {
              'options': ['একেবারেই খাচ্ছে না'],
            },
          },
          {
            'id': 'e',
            'type': 'single',
            'text': 'জাবর কাটছে কি?',
            'categoryTitle': 'খাওয়া ও পানি',
            'flags': {
              'options': ['না'],
            },
          },
          for (var i = 5; i < 12; i++)
            {
              'id': 'q$i',
              'type': 'text',
              'text': 'অন্য তথ্য',
              'categoryTitle': 'অন্যান্য',
            },
        ],
        'answers': {
          'a': 104,
          'b': '১–২ দিন',
          'c': 'নেতিয়ে আছে',
          'd': 'একেবারেই খাচ্ছে না',
          'e': 'না',
          for (var i = 5; i < 10; i++) 'q$i': 'না',
        },
      };
    }
    if (path.endsWith('/q-group')) {
      return {
        'id': 'q-group',
        'title': 'জ্বর ও সাধারণ অবস্থা',
        'status': 'DRAFT',
        'role': 'PATIENT',
        'questions': [
          {
            'id': 'c',
            'type': 'single',
            'text': 'কতদিন ধরে সমস্যা?',
            'options': ['আজ থেকে', '১–২ দিন', '৩–৭ দিন', 'এক সপ্তাহের বেশি'],
          },
          {
            'id': 'd',
            'type': 'number',
            'text': 'শরীরের তাপমাত্রা (°F)',
            'unit': '°F',
            'required': false,
          },
          {
            'id': 'e',
            'type': 'multi',
            'text': 'যে লক্ষণ দেখা যাচ্ছে (একাধিক)',
            'options': [
              'খাচ্ছে না',
              'দুধ কমেছে',
              'ডায়রিয়া',
              'কাশি',
              'খোঁড়াচ্ছে',
            ],
            'required': false,
          },
          {'id': 'a', 'type': 'text', 'text': 'প্রাণীর নাম', 'required': false},
          {'id': 'b', 'type': 'text', 'text': 'প্রজাতি', 'required': false},
          for (var i = 5; i < 12; i++)
            {
              'id': 'q$i',
              'type': 'text',
              'text': 'Question $i',
              'required': false,
            },
        ],
      };
    }
    if (path.endsWith('/q-review-form')) {
      return {
        'id': 'q-review-form',
        'title': 'জ্বর ও সাধারণ অবস্থা',
        'status': 'DRAFT',
        'role': 'PATIENT',
        'questions': [
          for (var i = 0; i < 12; i++)
            {
              'id': 'q$i',
              'type': 'text',
              'text': [
                'জ্বর আছে কি?',
                'তাপমাত্রা',
                'কত দিন ধরে অসুস্থ?',
                'আচরণ',
                'খাবার খাচ্ছে কি?',
                'জাবর কাটছে কি?',
                'পানি খাচ্ছে কি?',
                'খাবারের ধরন',
                'অন্য লক্ষণ',
                'আগের চিকিৎসা',
                'ওষুধ',
                'অন্য তথ্য',
              ][i],
              'required': false,
              'unit': i == 1 ? '°ফা' : null,
              'categoryTitle': i < 4
                  ? 'জ্বর ও সাধারণ অবস্থা'
                  : i < 8
                  ? 'খাওয়া ও পানি'
                  : 'অন্যান্য',
            },
        ],
      };
    }
    if (path.endsWith('/q-single-form')) {
      return {
        'id': 'q-single-form',
        'title': 'জ্বর ও সাধারণ অবস্থা',
        'status': 'DRAFT',
        'role': 'PATIENT',
        'questions': [
          {
            'id': 'a',
            'type': 'single',
            'text': 'গা গরম কি?',
            'options': ['হ্যাঁ', 'না'],
          },
          {
            'id': 'b',
            'type': 'single',
            'text': 'খাবার খাচ্ছে কি?',
            'options': ['খাচ্ছে', 'খাচ্ছে না'],
          },
          {
            'id': 'c',
            'type': 'single',
            'text': 'কত দিন ধরে অসুস্থ?',
            'options': [
              'আজ থেকে',
              '১–২ দিন',
              '৩–৫ দিন',
              '৬–১০ দিন',
              'এক সপ্তাহের বেশি',
            ],
          },
          for (var i = 3; i < 12; i++)
            {
              'id': 'q$i',
              'type': 'text',
              'text': 'Question $i',
              'required': false,
            },
        ],
      };
    }
    if (path.endsWith('/patient-summary')) {
      return {
        'ownerName': 'রহিমা বেগম',
        'animal': {
          'name': 'লালি',
          'species': {'labelBn': 'গরু', 'labelEn': 'Cow'},
          'breed': {'labelBn': 'ক্রস', 'labelEn': 'Cross'},
          'dateOfBirth': '${DateTime.now().year - 4}-01-01',
          'weightKg': '৩৫০',
          'lastVaccination': {'name': 'টিকা', 'date': '2026-08-20'},
        },
        'forms': [
          {
            'title': 'প্রশ্নপত্র',
            'items': [
              {'q': 'কতদিন ধরে সমস্যা?', 'a': '১–২ দিন'},
              {'q': 'তাপমাত্রা (°F)', 'a': '১০৪'},
              {'q': 'লক্ষণ', 'a': 'খাচ্ছে না, দুধ কমেছে'},
              {'q': 'শেষ ওষুধ', 'a': 'দেওয়া হয়নি'},
            ],
          },
        ],
        'previous': [],
      };
    }
    if (path.endsWith('/questionnaires/q-d03')) {
      return {
        'status': 'ANSWERED',
        'answers': {for (var i = 0; i < 12; i++) 'q$i': 'answer'},
      };
    }
    if (path.endsWith('/conversation')) {
      if (path.contains('consult-d03')) {
        return {
          'canMessage': true,
          'callsConfigured': true,
          'isDoctor': true,
          'status': 'IN_PROGRESS',
          'peer': {'userId': 'patient-1'},
          'readUpTo': {},
        };
      }
      if (path.contains('consult-u13')) {
        return {
          'canMessage': false,
          'callsConfigured': true,
          'isDoctor': false,
          'status': 'COMPLETED',
          'peer': {'userId': 'doctor-1'},
          'readUpTo': {},
        };
      }
      if (path.contains('consult-u06')) {
        return {
          'canMessage': true,
          'callsConfigured': true,
          'isDoctor': false,
          'status': 'COMPLETED',
          'peer': {'userId': 'doctor-1'},
          'readUpTo': {'doctor-1': 3},
        };
      }
      return {
        'canMessage': true,
        'callsConfigured': true,
        'isDoctor': false,
        'status': 'IN_PROGRESS',
        'peer': {'userId': 'doctor-1'},
        'readUpTo': {'doctor-1': 3},
      };
    }
    if (path.contains('/messages')) {
      if (path.contains('c-d03')) {
        return {
          'messages': [
            for (final (seq, type, text, mine) in [
              (
                1,
                'TEXT',
                'আপনার গাভীর সমস্যা শুনলাম। আমি কয়েকটি প্রশ্ন পাঠাচ্ছি।',
                true,
              ),
              (
                2,
                'FORM',
                '{"questionnaireId":"q-d03","title":"প্রশ্নপত্র","count":12}',
                true,
              ),
              (3, 'IMAGE', '', false),
              (4, 'TEXT', 'ডাক্তার সাহেব, তাপমাত্রা মেপেছি ১০৪।', false),
              (5, 'CALL', '{"mode":"VIDEO","durationSeconds":480}', false),
              (6, 'TEXT', 'ঠিক আছে, প্রেসক্রিপশন লিখছি।', true),
            ])
              {
                'id': 'd$seq',
                'seq': seq,
                'type': type,
                'text': text,
                'mine': mine,
                'createdAt': '2026-12-20T10:05:00',
                if (type == 'IMAGE') 'attachmentId': 'img1',
              },
          ],
        };
      }
      if (path.contains('c-u13')) {
        return {
          'messages': [
            {
              'id': 'u13m1',
              'seq': 1,
              'type': 'TEXT',
              'text': 'ওষুধ দেওয়ার পর কি আবার জানাব?',
              'mine': false,
              'createdAt': '2026-12-19T09:12:00',
            },
            {
              'id': 'u13m2',
              'seq': 2,
              'type': 'RX',
              'text': '{"prescriptionId":"rx1","version":2,"followUpDays":5}',
              'mine': false,
              'createdAt': '2026-12-19T09:13:00',
            },
          ],
        };
      }
      if (path.contains('c-u06')) {
        return {
          'messages': [
            for (final (i, type, text, mine) in [
              (
                1,
                'TEXT',
                'গাভীটি গতকাল থেকে খাচ্ছে না। জ্বর আছে মনে হচ্ছে।',
                false,
              ),
              (2, 'TEXT', 'জি ডাক্তার সাহেব, দুধও কমে গেছে।', true),
              (
                3,
                'FORM',
                '{"questionnaireId":"q1","title":"প্রশ্নপত্র","count":12}',
                false,
              ),
              (4, 'CALL', '{"mode":"VIDEO","durationSeconds":480}', false),
              (5, 'RX', '{"prescriptionId":"rx1","version":2}', false),
            ])
              {
                'id': 'm$i',
                'seq': i,
                'type': type,
                'text': text,
                'mine': mine,
                'createdAt': '2026-12-20T10:0$i:00',
              },
          ],
        };
      }
      return {
        'messages': [
          {
            'id': 'm1',
            'seq': 1,
            'type': 'TEXT',
            'text':
                'আপনার প্রাণীর অবস্থা বুঝতে কিছু প্রশ্ন পাঠাচ্ছি। উত্তর দিন।',
            'mine': false,
            'createdAt': '2026-12-20T10:30:00',
          },
          {
            'id': 'm2',
            'seq': 2,
            'type': 'FORM',
            'text':
                '{"questionnaireId":"q1","title":"জ্বর ও খাওয়া","count":12}',
            'mine': false,
            'createdAt': '2026-12-20T10:31:00',
          },
          {
            'id': 'm3',
            'seq': 3,
            'type': 'TEXT',
            'mine': true,
            'text': 'জি ডাক্তার সাহেব, এখনই দিচ্ছি',
            'createdAt': '2026-12-20T10:32:00',
          },
        ],
      };
    }
    if (path.endsWith('/reactions')) {
      return {'reactions': []};
    }
    if (path.contains('/questionnaires/')) {
      return {
        'id': 'q1',
        'title': 'Fever and general condition',
        'status': 'DRAFT',
        'role': 'PATIENT',
        'questions': [
          {
            'id': 'q-single',
            'type': 'single',
            'text': 'How long has the animal been ill?',
            'required': true,
            'options': ['Today', '1–2 days', '3–5 days', 'More than a week'],
          },
          {
            'id': 'q-multi',
            'type': 'multi',
            'text': 'What is the udder condition?',
            'required': false,
            'options': ['Normal', 'Swollen', 'Hard', 'Hot'],
          },
          {
            'id': 'q-number',
            'type': 'number',
            'text': 'What is the temperature?',
            'required': false,
            'unit': '°F',
          },
          {
            'id': 'q-text',
            'type': 'text',
            'text': 'What medicine was given?',
            'required': false,
          },
        ],
      };
    }
    return {};
  }

  void dispose() => api.dispose();

  TelemedRequest get request =>
      (method, path, [body]) => api.telemedRequest(method, path, body);
}

Future<void> _loadHarnessFonts() async {
  final bytes = await File('assets/fonts/NotoSansBengali.ttf').readAsBytes();
  final loader = FontLoader('NotoSansBengali')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
  final sdkBin = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final icons = File(
    '${sdkBin.path}/artifacts/material_fonts/materialicons-regular.otf',
  );
  final iconBytes = await icons.readAsBytes();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.view(iconBytes.buffer)))).load();
}

final _appearance = ValueNotifier((Brightness.light, 1.0));

Future<void> _writeVariant(WidgetTester tester, String name) async {
  final render = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('telemed-harness')),
  );
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
        '../design-handoff/telemed-final-design/implemented/variants/$name.png',
      );
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump();

  final render = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('telemed-harness')),
  );
  // Engine image encoding needs the real event loop, outside widget fake time.
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 1);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
        '../design-handoff/telemed-final-design/implemented/$name.png',
      );
      file.parent.createSync(recursive: true);
      if (!file.existsSync() || const bool.fromEnvironment('TELEMED_CAPTURE')) {
        file.writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    } finally {
      image.dispose();
    }
  });
  if (const bool.fromEnvironment('TELEMED_VARIANTS')) {
    for (final (width, height, brightness, scale) in [
      (320.0, 844.0, Brightness.light, 1.0),
      (360.0, 844.0, Brightness.light, 1.0),
      (393.0, 844.0, Brightness.light, 1.0),
      (720.0, 900.0, Brightness.light, 1.0),
      (390.0, 844.0, Brightness.dark, 1.0),
      (360.0, 844.0, Brightness.light, 1.3),
      (390.0, 844.0, Brightness.dark, 1.3),
    ]) {
      tester.view.physicalSize = Size(width, height);
      _appearance.value = (brightness, scale);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await _writeVariant(
        tester,
        '$name-${width.toInt()}-${brightness.name}-${scale}x',
      );
    }
    tester.view.physicalSize = const Size(390, 844);
    _appearance.value = (Brightness.light, 1.0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Widget _wrap(Widget child) => MaterialApp(
  builder: (context, navigator) => ValueListenableBuilder<(Brightness, double)>(
    valueListenable: _appearance,
    builder: (context, settings, _) => Theme(
      data: app.PraniDoctorUserApp.themeFor(settings.$1),
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(settings.$2)),
        child: RepaintBoundary(
          key: const Key('telemed-harness'),
          child: navigator!,
        ),
      ),
    ),
  ),
  localizationsDelegates: const [
    DefaultMaterialLocalizations.delegate,
    DefaultWidgetsLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en', 'US')],
  theme: app.PraniDoctorUserApp.themeFor(Brightness.light),
  home: child,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadHarnessFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('Q01 SpeciesPatient fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        app.DoctorBookingScreen(
          api: h.api,
          language: app.AppLanguage.bengali,
          doctorId: 'doctor-1',
          instant: true,
        ),
      ),
    );
    // The redesign preselects the owner's first registered animal and keeps a
    // single free-text problem field; there is no species chip or breed/age
    // form on this screen any more.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byType(TextField).last,
      'গতকাল থেকে জ্বর, খাওয়া বন্ধ',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, 'Q01-SpeciesPatient');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Q02 SpeciesDoctor fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireBuilderPage(
          request: h.request,
          english: false,
          consultationId: 'c1',
          speciesCode: 'COW',
          speciesLabel: 'গরু',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('বদলান'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('মহিষ'));
    await tester.pump(const Duration(milliseconds: 200));
    await _capture(tester, 'Q02-SpeciesDoctor');
    await tester.tap(find.text('প্রজাতি বদলান'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('প্রজাতি: মহিষ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Q03-DoctorBuild fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireBuilderPage(
          request: h.request,
          english: false,
          consultationId: 'c1',
          speciesCode: 'COW',
          speciesLabel: 'গরু',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('জ্বর'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'Q03-DoctorBuild');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q04-DoctorSend fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireBuilderPage(
          request: h.request,
          english: false,
          consultationId: 'c1',
          speciesCode: 'COW',
          speciesLabel: 'গরু',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('জ্বর'));
    await tester.pump();
    await tester.tap(find.text('পাঠানোর আগে দেখুন'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'Q04-DoctorSend');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q05-PatientChatCard fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c1',
          consultationId: 'c1',
          peer: 'ডা. আরিফ হোসেন',
          enablePolling: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'Q05-PatientChatCard');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q06-AnswerSingle fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireAnswerPage(
          request: h.request,
          english: false,
          questionnaireId: 'q-single-form',
          consultationId: 'c1',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('হ্যাঁ'));
    await tester.pump();
    await tester.tap(find.text('পরের'));
    await tester.pump();
    await tester.tap(find.text('খাচ্ছে না'));
    await tester.pump();
    await tester.tap(find.text('পরের'));
    await tester.pump();
    await tester.tap(find.text('১–২ দিন'));
    await tester.pump();
    await _capture(tester, 'Q06-AnswerSingle');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q07-OwnQuestion fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireBuilderPage(
          request: h.request,
          english: false,
          consultationId: 'c1',
          speciesCode: 'COW',
          speciesLabel: 'গরু',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(Icons.edit_note));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'Q07-OwnQuestion');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q08-AnswerReview fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    SharedPreferences.setMockInitialValues({
      'telemed_qdraft_q-review-form': '{"q0":"হ্যাঁ","q1":104,"q2":"১–২ দিন","q3":"নেতিয়ে আছে","q4":"খাচ্ছে না","q5":"না","q6":"কম"}',
    });
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireAnswerPage(
          request: h.request,
          english: false,
          questionnaireId: 'q-review-form',
          consultationId: 'c1',
          grouped: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 11; i++) {
      await tester.tap(find.text('পরের'));
      await tester.pump();
    }
    await tester.tap(find.text('পর্যালোচনা'));
    await tester.pump();
    await _capture(tester, 'Q08-AnswerReview');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q09-ExitDraft fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireAnswerPage(
          request: h.request,
          english: false,
          questionnaireId: 'q-single-form',
          consultationId: 'c1',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('হ্যাঁ'));
    await tester.pump();
    await tester.tap(find.byTooltip('পিছনে'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'Q09-ExitDraft');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q10-DoctorAnswers fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireAnswerPage(
          request: h.request,
          english: false,
          questionnaireId: 'q-doctor-form',
          consultationId: 'c1',
          senderName: 'রহিমা বেগমের উত্তর',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'Q10-DoctorAnswers');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Q11-AnswersToRx fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionPage(
          request: h.request,
          english: false,
          consultationId: 'consult-q11',
          fromAnswers: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'Q11-AnswersToRx');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U02-DoctorType fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        app.ConsultationTypeScreen(
          api: h.api,
          language: app.AppLanguage.bengali,
          doctorId: 'doctor-1',
          profile: {
            'name': 'ডা. আরিফ হোসেন',
            'scheduledEnabled': true,
            'hasHours': true,
            'instantAvailable': true,
            'onlineFeeBdt': 200,
            'emergencyFeeBdt': 400,
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U02-DoctorType');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U03-PaymentConsent fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        app.PaymentConsentScreen(
          language: app.AppLanguage.bengali,
          doctor: 'ডা. আরিফ হোসেন',
          animal: 'লালি · গাভী',
          type: 'চ্যাট পরামর্শ',
          fee: '200',
          balance: 500,
          allowWallet: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    for (final label in [
      'চ্যাট ও কল অ্যাপের ভেতরেই হবে।',
      'টেলিমেডিসিন পরামর্শের সীমা বুঝেছি।',
      'পেমেন্টের শর্ত ও ফেরতের নিয়ম বুঝেছি।',
    ]) {
      await tester.tap(find.textContaining(label));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byType(Checkbox), findsNWidgets(3));
    expect(
      tester
          .widgetList<Checkbox>(find.byType(Checkbox))
          .every((box) => box.value == true),
      isTrue,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, 'U03-PaymentConsent');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U04-Waiting fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        app.InstantWaitingScreen(
          api: h.api,
          id: 'waiting-1',
          language: app.AppLanguage.bengali,
          doctorName: 'ডা. আরিফ হোসেন',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U04-Waiting');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U05-Inbox fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedInbox(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U05-Inbox');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U06-Chat fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c-u06',
          consultationId: 'consult-u06',
          peer: 'ডা. আরিফ হোসেন',
          enablePolling: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('জি ডাক্তার সাহেব, দুধও কমে গেছে।'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'U06-Chat');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U07-Questionnaire fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireAnswerPage(
          request: h.request,
          english: false,
          questionnaireId: 'q-group',
          consultationId: 'c1',
          grouped: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('১–২ দিন'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '104');
    await tester.tap(find.text('খাচ্ছে না'));
    await tester.pump();
    await tester.tap(find.text('দুধ কমেছে'));
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, 'U07-Questionnaire');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U08-Prescription fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionView(
          request: h.request,
          english: false,
          id: 'rx1',
          onContactDoctor: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U08-Prescription');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U09-IncomingCall fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        IncomingCallScreen(
          call: {
            'id': 'call-1',
            'mode': 'VIDEO',
            'peer': {'name': 'ডা. আরিফ হোসেন'},
          },
          request: h.request,
          english: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U09-IncomingCall');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U10-VideoCall fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        PraniCallScreen(
          english: false,
          peer: 'ডা. আরিফ হোসেন',
          video: true,
          connected: true,
          mic: true,
          camera: true,
          speaker: false,
          busy: false,
          status: null,
          startedAt: DateTime.now().subtract(const Duration(seconds: 253)),
          onBack: () {},
          onEnd: () {},
          onMic: () {},
          onCamera: () {},
          onSwitchCamera: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U10-VideoCall');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U11-ChatMenu fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c-u06',
          consultationId: 'consult-u06',
          peer: 'ডা. আরিফ হোসেন',
          enablePolling: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(Icons.more_vert).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, 'U11-ChatMenu');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U12-Review fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedReviewScreen(
          english: false,
          doctor: 'ডা. আরিফ হোসেন',
          animal: 'লালি (গাভী)',
          version: 2,
          onPrescription: () {},
          onSubmit: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('4 / 5'));
    await tester.tap(find.text('ভালো ব্যাখ্যা'));
    await tester.tap(find.text('দ্রুত সাড়া'));
    await tester.pump();
    await _capture(tester, 'U12-Review');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('U13-ChatClosed fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c-u13',
          consultationId: 'consult-u13',
          peer: 'ডা. আরিফ হোসেন',
          enablePolling: false,
          doctorProfileId: 'doctor-profile',
          onBookDoctor: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'U13-ChatClosed');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D01-Dashboard fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedDoctorDashboard(
          english: false,
          online: true,
          activeCount: 5,
          todayCalls: 1,
          onOnline: (_) {},
          onDetails: (_) {},
          onAccept: (_) {},
          requests: [
            {
              'peerName': 'রহিমা বেগম',
              'intakeAnimalType': 'গরু',
              'intakeProblem': 'গতকাল থেকে খাচ্ছে না, জ্বর, দুধ কমেছে।',
              'respondBy': DateTime.now()
                  .add(const Duration(minutes: 3, seconds: 40))
                  .toIso8601String(),
            },
            {
              'peerName': 'কামাল হোসেন',
              'intakeAnimalType': 'ছাগল',
              'intakeProblem': 'গলা দিয়ে শব্দ করছে।',
              'respondBy': DateTime.now()
                  .add(const Duration(minutes: 4, seconds: 10))
                  .toIso8601String(),
            },
          ],
          tasks: [
            {'label': 'প্রেসক্রিপশন বাকি', 'name': 'লালি · গাভী'},
            {'label': 'প্রশ্নের উত্তর এসেছে', 'name': 'কবনা · ছাগল'},
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'D01-Dashboard');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D02-RequestDetail fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedDoctorRequestDetail(
          english: false,
          request: {
            'peerName': 'রহিমা বেগম',
            'intakeAnimalType': 'গরু',
            'intakeProblem': 'গতকাল থেকে খাচ্ছে না, জ্বর আছে এবং দুধ কমেছে।',
            'feeBdt': '800.00',
            'respondBy': DateTime.now()
                .add(const Duration(minutes: 3, seconds: 40))
                .toIso8601String(),
          },
          onVideo: () {},
          onChat: () {},
          onDecline: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'D02-RequestDetail');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D03-Chat fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c-d03',
          consultationId: 'consult-d03',
          peer: 'রহিমা বেগম',
          enablePolling: false,
          animalName: 'লালি · গাভী',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'D03-Chat');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D04-PatientSummary fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPatientSummaryPage(
          request: h.request,
          english: false,
          consultationId: 'consult-d04',
          onMoreQuestions: () {},
          onPrescription: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    await _capture(tester, 'D04-PatientSummary');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D05-QuestionnaireCreate fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedQuestionnaireBuilderPage(
          request: h.request,
          english: false,
          consultationId: 'consult-d05',
          speciesCode: 'COW',
          speciesLabel: 'গাভী',
          patientName: 'রহিমা বেগম',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('জ্বর'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, 'D05-QuestionnaireCreate');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('D06-CompleteSheet fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedChatPage(
          request: h.request,
          download: h.api.telemedDownload,
          english: false,
          conversationId: 'c-d03',
          consultationId: 'consult-d03',
          peer: 'রহিমা বেগম',
          enablePolling: false,
          animalName: 'লালি · গাভী',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text('সেবা সম্পন্ন'));
    await tester.tap(find.text('সেবা সম্পন্ন'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _capture(tester, 'D06-CompleteSheet');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('P01-RxPatient fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionPage(
          request: h.request,
          english: false,
          consultationId: 'consult-rx',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'P01-RxPatient');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('P02-RxDiagnosis fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionPage(
          request: h.request,
          english: false,
          consultationId: 'consult-rx2',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('পরের ধাপ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'P02-RxDiagnosis');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('P03-RxMedicine fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionPage(
          request: h.request,
          english: false,
          consultationId: 'consult-rx3',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('পরের ধাপ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('পরের ধাপ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).first, 'ওষুধ ক');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await _capture(tester, 'P03-RxMedicine');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('P04-RxReview fixed state screenshot', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _HarnessApi();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      _wrap(
        TelemedPrescriptionPage(
          request: h.request,
          english: false,
          consultationId: 'consult-rx4',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('পরের ধাপ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _capture(tester, 'P04-RxReview');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
