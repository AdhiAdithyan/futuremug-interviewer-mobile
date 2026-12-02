import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';
import 'package:futuremug_interviewer/features/interviews/data/interviews_repository.dart';
import 'package:futuremug_interviewer/features/interviews/domain/interview.dart';
import 'package:futuremug_interviewer/features/notifications/data/notifications_repository.dart';
import 'package:futuremug_interviewer/features/requests/data/requests_repository.dart';

import '../helpers/test_app.dart';

void main() {
  test('sign in, then sign out', () async {
    final c = createTestContainer();
    addTearDown(c.dispose);
    final auth = c.read(authControllerProvider.notifier);
    await auth.ready;
    expect(c.read(authControllerProvider), isA<Unauthenticated>());

    await auth.signIn(email: 'panel@example.com', password: 'secret');
    expect(c.read(authControllerProvider), isA<Authenticated>());

    await auth.signOut();
    expect(c.read(authControllerProvider), isA<Unauthenticated>());
  });

  test('wrong password shows the server message', () async {
    final c = createTestContainer();
    addTearDown(c.dispose);
    await expectLater(
      c
          .read(authControllerProvider.notifier)
          .signIn(email: 'panel@example.com', password: 'wrong'),
      throwsA(isA<UnauthorizedException>()),
    );
  });

  test('accept books the interview and removes the request', () async {
    final c = createTestContainer();
    addTearDown(c.dispose);
    await c
        .read(authControllerProvider.notifier)
        .signIn(email: 'p@x.com', password: 'x');
    final repo = c.read(requestsRepositoryProvider);

    final detail = await repo.detail(41);
    final free = detail.slots.firstWhere((s) => s.isSelectable);
    final result = await repo.accept(41, slotStart: free.startRaw);
    expect(result.interview?.interviewId, 101);
    expect((await repo.list()).any((r) => r.requestId == 41), isFalse);
  });

  test('clashing slot and taken request return 409', () async {
    final c = createTestContainer();
    addTearDown(c.dispose);
    await c
        .read(authControllerProvider.notifier)
        .signIn(email: 'p@x.com', password: 'x');
    final repo = c.read(requestsRepositoryProvider);

    final detail = await repo.detail(41);
    final clash = detail.slots.firstWhere((s) => !s.isSelectable);
    await expectLater(
      repo.accept(41, slotStart: clash.startRaw),
      throwsA(
        isA<ConflictException>().having((e) => e.code, 'code', 'slot_clash'),
      ),
    );

    final other = await repo.detail(42);
    await expectLater(
      repo.accept(42, slotStart: other.slots.first.startRaw),
      throwsA(
        isA<ConflictException>().having((e) => e.code, 'code', 'already_taken'),
      ),
    );
  });

  test('confirm attendance and mark notifications read', () async {
    final c = createTestContainer();
    addTearDown(c.dispose);
    await c
        .read(authControllerProvider.notifier)
        .signIn(email: 'p@x.com', password: 'x');

    final interviews = c.read(interviewsRepositoryProvider);
    final page = await interviews.list();
    final open = page.interviews.firstWhere((i) => i.canConfirm);
    await interviews.respond(
      open.interviewId,
      answer: AttendanceAnswer.confirmed,
    );
    final after = await interviews.detail(open.interviewId);
    expect(after.confirmation, AttendanceAnswer.confirmed);

    final inbox = c.read(notificationsRepositoryProvider);
    expect((await inbox.list()).unread, greaterThan(0));
    expect(await inbox.markRead(all: true), 0);
  });
}
