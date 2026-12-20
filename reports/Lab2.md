# Домашнее задание № 2 — JFrog Artifactory

> PRO-уровень · задания PRO 01–10

**ФИО:** Хисматулин Т.Д.

## Цель работы

Автоматизировать публикацию и развёртывание артефактов, настроить права доступа и разные типы репозиториев, подготовить CI/CD.

**Стенд:** Artifactory OSS, PostgreSQL, Docker Compose, Git Bash. API — `http://localhost:8081/artifactory`.

Пароли в листингах скрыты; перед запуском требуется задать собственные учётные данные.

## Содержание

| Задание | Результат |

| --- | --- |

| [PRO 01](#pro-01) | Оставлены 1.0.3 и 1.0.4 |

| [PRO 02](#pro-02) | Публикация 1.1.0; проверка HTTP 401 |

| [PRO 03](#pro-03) | Автоматический деплой 1.1.0 и 1.1.1 |

| [PRO 04](#pro-04) | HTTP 201 / 403 |

| [PRO 05](#pro-05) | Переменная окружения и .netrc |

| [PRO 06](#pro-06) | Повторный запрос в 17 раз быстрее |

| [PRO 07](#pro-07) | HTTP 200 |

| [PRO 08](#pro-08) | SHA-256 совпали |

| [PRO 09](#pro-09) | Успешный и ошибочный запуск |

| [PRO 10](#pro-10) | Workflow подготовлен, запуск не выполнялся |



<a id="pro-01"></a>

## PRO 01 — Очистка старых версий

До очистки в myapp-local/myapp находилось шесть каталогов — 1.0.0, 1.0.1, 1.0.1-checked, 1.0.2, 1.0.3 и 1.0.4.

**Листинг 1. Скрипт cleanup.sh**

```bash
#!/usr/bin/env bash
# cleanup.sh — оставляет 2 последние версии myapp, остальные удаляет
set -euo pipefail

PASSWORD="********"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
KEEP=2

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | grep -o '"uri" : "/[^"]*"' \
  | sed 's#"uri" : "/##; s#"##' \
  | sort -V)

total=$(echo "$versions" | wc -l | tr -d ' ')
echo "Найдено версий: $total, оставляем последние $KEEP"

to_delete=$(echo "$versions" | head -n "$((total - KEEP))")

for v in $to_delete; do
  curl -fsS -u "admin:$PASSWORD" -X DELETE -o /dev/null "$ART_URL/$REPO/myapp/$v/"
  echo "Удалено: $v"
done
```

Скрипт удалил четыре каталога, включая 1.0.1-checked. В хранилище остались версии 1.0.3 и 1.0.4.

![Запуск cleanup.sh и удаление старых версий](lab2-images/01.png)

*Запуск cleanup.sh и удаление старых версий.*

![Список версий после очистки](lab2-images/02.png)

*Список версий после очистки.*



<a id="pro-02"></a>

## PRO 02 — Публикация приложения

**Листинг 2. Скрипт publish.sh**

```bash
#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Использование: ./publish.sh <версия>}"
PASSWORD="********"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
ART_NAME="myapp-$VERSION.tar.gz"

tar -czf "$ART_NAME" -C myapp .

CODE=$(curl -s -u "admin:$PASSWORD" -o /dev/null -w "%{http_code}" \
  -T "$ART_NAME" \
  "$ART_URL/$REPO/myapp/$VERSION/$ART_NAME")

if [[ "$CODE" == "201" ]]; then
  echo "Опубликовано: $REPO/myapp/$VERSION/$ART_NAME"
else
  echo "Ошибка публикации: HTTP $CODE" >&2
  exit 1
fi
```

Версия 1.1.0 успешно опубликована в myapp-local. При вводе неправильного пароля сервер вернул HTTP 401, а скрипт завершился с кодом 1.

![Публикация версии 1.1.0 и проверка неверного пароля](lab2-images/03.png)

*Публикация версии 1.1.0 и проверка неверного пароля.*



<a id="pro-03"></a>

## PRO 03 — Развёртывание последней версии

**Листинг 3. Скрипт deploy.sh**

```bash
#!/usr/bin/env bash
set -euo pipefail

PASSWORD="********"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | grep -o '"uri" : "/[^"]*"' \
  | sed 's#"uri" : "/##; s#"##' \
  | sort -V)

latest=$(echo "$versions" | tail -n 1)

echo "Последняя версия: $latest"

file="myapp-$latest.tar.gz"

curl -fsS -u "admin:$PASSWORD" -o "/tmp/$file" \
  "$ART_URL/$REPO/myapp/$latest/$file"

rm -rf deploy && mkdir deploy

tar -xzf "/tmp/$file" -C deploy

echo "Развёрнута версия: $(cat deploy/VERSION)"
```

При первом запуске развёрнута версия 1.1.0. После публикации версии 1.1.1 повторный запуск deploy.sh автоматически выбрал и развернул новую версию.

![Деплой до и после публикации версии 1.1.1](lab2-images/04.png)

*Деплой до и после публикации версии 1.1.1.*



<a id="pro-04"></a>

## PRO 04 — Права пользователя developer

Пользователю developer предоставлены права на чтение и загрузку в myapp-local. Загрузка test.txt завершилась с HTTP 201. При попытке удаления этого файла получен HTTP 403.

![Успешная загрузка файла с кодом HTTP 201](lab2-images/05.png)

*Успешная загрузка файла с кодом HTTP 201.*

![Отказ в удалении файла с кодом HTTP 403](lab2-images/06.png)

*Отказ в удалении файла с кодом HTTP 403.*

Для публикации новых сборок пользователю CI достаточно прав на чтение и загрузку. Без права удаления ошибочный запуск скрипта не сможет стереть предыдущие версии.



<a id="pro-05"></a>

## PRO 05 — Хранение пароля вне скрипта

Пароль перенесён из publish.sh в переменную окружения ART_PASSWORD:

```bash
PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
```

Для авторизации curl настроен файл .netrc. Запрос списка репозиториев с ключом -n успешно вернул example-repo-local и myapp-local без указания пароля в команде.

![Получение списка репозиториев с помощью .netrc](lab2-images/07.png)

*Получение списка репозиториев с помощью .netrc.*

Для CI я бы выбрал переменную окружения. Система сборки получает пароль из хранилища секретов и передаёт его скрипту на время запуска.



<a id="pro-06"></a>

## PRO 06 — Кэширование зависимостей Maven

Создан remote-репозиторий maven-central. Время первой загрузки junit-4.13.2.jar: 1,128 с.

Время повторной загрузки: 0,067 с. Повторная загрузка из кэша заняла примерно в 17 раз меньше времени.

![Сравнение времени двух загрузок](lab2-images/08.png)

*Сравнение времени двух загрузок.*

В дереве Artifactory появился файл junit-4.13.2.jar; путь в хранилище указывает на maven-central-cache.

![Файл JUnit в кэше maven-central](lab2-images/09.png)

*Файл JUnit в кэше maven-central.*

В локальный репозиторий пользователи загружают свои сборки. Удалённый репозиторий получает зависимости из внешнего источника и сохраняет копии в кэше для повторных запросов.



<a id="pro-07"></a>

## PRO 07 — Виртуальный репозиторий myapp-all

Создан виртуальный репозиторий myapp-all, включающий maven-central. Запрос файла junit-4.13.2.jar через myapp-all вернул HTTP 200.

![Успешное скачивание через myapp-all](lab2-images/10.png)

*Успешное скачивание через myapp-all.*

Если один и тот же путь есть в локальном и удалённом репозиториях, Artifactory обычно сначала проверяет локальный. Ограничение поиска внутренних пакетов во внешних источниках снижает риск подмены зависимости (dependency confusion).



<a id="pro-08"></a>

## PRO 08 — Перенос версии 1.2.0 из dev в prod

Архив версии 1.2.0 опубликован в myapp-dev-local, затем скачан и загружен без пересборки в myapp-prod-local.

Контрольные суммы SHA-256 в DEV и PROD совпали:

![Совпадение SHA-256 в DEV и PROD](lab2-images/11.png)

*Совпадение SHA-256 в DEV и PROD.*

При повторной сборке могут измениться зависимости или параметры сборки. Перенос проверенного архива позволяет развернуть в prod именно тот файл, который прошёл тестирование в dev.



<a id="pro-09"></a>

## PRO 09 — Публикация и деплой в одном пайплайне

**Листинг 4. Скрипт pipeline.sh**

```bash
#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Использование: ./pipeline.sh <версия>}"

echo "=== Этап 1: публикация $VERSION ==="
(cd ../pro02-publish && ./publish.sh "$VERSION")

echo "=== Этап 2: деплой ==="
(cd ../pro03-deploy && ./deploy.sh)

echo "=== Этап 3: проверка ==="
ACTUAL=$(cat ../pro03-deploy/deploy/VERSION)

if [[ "$ACTUAL" == "$VERSION" ]]; then
  echo "OK: в продуктиве версия $ACTUAL"
else
  echo "ПРОВАЛ: просили $VERSION, а развернулась $ACTUAL" >&2
  exit 1
fi
```

Пайплайн успешно опубликовал и развернул версию 1.3.0. Для проверки ошибочного запуска в publish.sh добавлена проверка соответствия запрошенной версии содержимому myapp/VERSION. При запуске с версией 9.9.9 выполнение остановилось на этапе публикации.

![Успешный и ошибочный запуски пайплайна](lab2-images/12.png)

*Успешный и ошибочный запуски пайплайна.*



<a id="pro-10"></a>

## PRO 10 — Автоматическая публикация в GitHub Actions

**Листинг 5. Workflow publish.yml**

```yaml
name: publish

on:
  push:
    branches: [main]

jobs:
  build-and-publish:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Подготовить приложение
        run: |
          mkdir myapp
          echo "print('hello from CI')" > myapp/main.py
          echo "${{ github.run_number }}" > myapp/VERSION

      - name: Упаковать артефакт
        run: tar -czf myapp-${{ github.run_number }}.tar.gz -C myapp .

      - name: Опубликовать в Artifactory
        run: |
          CODE=$(curl -s -o /dev/null -w "%{http_code}" \
            -u "${{ secrets.ART_USER }}:${{ secrets.ART_PASSWORD }}" \
            -T myapp-${{ github.run_number }}.tar.gz \
            "${{ secrets.ART_URL }}/myapp-local/myapp/${{ github.run_number }}/myapp-${{ github.run_number }}.tar.gz")
          if [ "$CODE" != "201" ]; then
            echo "Публикация не удалась: HTTP $CODE"
            exit 1
          fi
          echo "Опубликовано, код $CODE"
```

Workflow подготовлен и проверен на корректность синтаксиса YAML. Адрес сервера и учётные данные берутся из Secrets; фактический запуск на GitHub Actions не выполнялся, поскольку использовался локальный стенд.

При каждом push в ветку main GitHub Actions запускает описанные в файле шаги на отдельной машине. Такой запуск проще повторить, поскольку он не зависит от локальных файлов и настроек ноутбука разработчика.

## Вывод

В ходе работы реализованы очистка старых версий, публикация и автоматический деплой приложения. Проверены ограничения прав доступа, кэширование, виртуальный репозиторий и перенос артефактов без пересборки. Подготовлен локальный пайплайн и конфигурация GitHub Actions.
