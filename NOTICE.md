# Сторонние материалы

Лицензия MIT из файла [LICENSE](LICENSE) относится только к коду приложения. Материалы ниже входят в него со своими условиями.

| Материал | Лицензия | Где лежит |
| --- | --- | --- |
| Шрифт Onest | SIL Open Font License 1.1 | `assets/fonts/`, текст лицензии: `assets/fonts/LICENSE_Onest.txt` |
| Значки Lucide (`lucide_icons_flutter`) | ISC; часть значков восходит к Feather (MIT, Cole Bemis) | `assets/fonts/LucideSubset.ttf` |
| Пакеты Flutter и pub.dev | свои лицензии у каждого пакета | подключаются через `pubspec.yaml` |
| Снимок расписания, зачёты, экзамены и список преподавателей | данные из расписаний университета и факультета; права на данные остаются у их владельцев | `assets/seed/`, `tool/credits_2026.json` |
| Контуры зданий и улиц | © участники OpenStreetMap, [ODbL 1.0](https://www.openstreetmap.org/copyright) | `lib/domain/campus_map_data.dart` |
| Планы этажей корпусов 1 и 2 | Схемы приёмной комиссии, [donntu.ru](https://donntu.ru), перерисованы упрощённо | `lib/domain/campus_plans.dart` |
| Назначение кабинетов, кафедры, учебные планы, условия приёма | открытые разделы сайта donntu.ru; права у университета | `lib/domain/`, `assets/seed/plans.json` |

## Шрифт

Из вариативного файла Onest вырезаны статические начертания 400, 500, 600 и 700 без italic, оставлены латиница, кириллица и знаки (`tool/subset_fonts.py`).

## Значки

Из Lucide собран урезанный набор, в него вошли только значки, которые использует приложение.
