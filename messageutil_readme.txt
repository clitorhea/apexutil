MessagingUtil - Usage Guide

Purpose
  A reusable Apex utility for sending emails and custom notifications with
  simple request objects and pluggable sender implementations.

Email Examples
  Basic email to addresses:
    MessagingUtil.EmailRequest req = new MessagingUtil.EmailRequest();
    req.subject = 'Welcome';
    req.plainTextBody = 'Thanks for joining!';
    req.toAddresses.add('user@example.com');
    MessagingUtil.sendEmail(req);

  Email using an email template (requires target object):
    MessagingUtil.EmailRequest req = new MessagingUtil.EmailRequest();
    req.templateId = '00X...';
    req.targetObjectId = '005...';
    req.whatId = '001...';
    MessagingUtil.sendEmail(req);

  Email to multiple users (target per user):
    MessagingUtil.EmailRequest req = new MessagingUtil.EmailRequest();
    req.subject = 'Notice';
    req.plainTextBody = 'Hello!';
    req.toUserIds.add(UserInfo.getUserId());
    req.toUserIds.add('005...');
    MessagingUtil.sendEmail(req);

Notification Examples
  Custom notification by developer name:
    MessagingUtil.NotificationRequest req = new MessagingUtil.NotificationRequest();
    req.title = 'Task Assigned';
    req.body = 'A new task was assigned to you.';
    req.notificationTypeDeveloperName = 'Task_Assigned';
    req.targetId = '00T...';
    req.recipientUserIds.add(UserInfo.getUserId());
    MessagingUtil.sendNotification(req);

Notes
  - Email requests must include recipients and either a body or a template.
  - Template emails require a target object id.
  - Notification recipients are user ids (as strings).
  - Custom notification type can be provided by id or developer name.
