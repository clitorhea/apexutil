public with sharing class MessagingUtil {
    public interface EmailSender {
        List<Messaging.SendEmailResult> send(List<EmailRequest> requests);
    }

    public interface NotificationSender {
        void send(List<NotificationRequest> requests);
    }

    public class EmailRequest {
        public String subject;
        public String plainTextBody;
        public String htmlBody;
        public List<String> toAddresses = new List<String>();
        public List<String> ccAddresses = new List<String>();
        public List<String> bccAddresses = new List<String>();
        public List<Id> toUserIds = new List<Id>();
        public Id targetObjectId;
        public Id templateId;
        public Id whatId;
        public Id orgWideEmailAddressId;
        public Boolean useSignature;
        public Boolean saveAsActivity;
        public String replyTo;
        public String senderDisplayName;
    }

    public class NotificationRequest {
        public String title;
        public String body;
        public Id senderId;
        public Id targetId;
        public Id notificationTypeId;
        public String notificationTypeDeveloperName;
        public Set<String> recipientUserIds = new Set<String>();
    }

    public class MessagingConfigException extends Exception {}

    public class DefaultEmailSender implements EmailSender {
        public List<Messaging.SendEmailResult> send(List<EmailRequest> requests) {
            if (requests == null || requests.isEmpty()) {
                throw new MessagingConfigException('At least one EmailRequest is required.');
            }
            List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
            for (EmailRequest request : requests) {
                messages.addAll(buildEmailMessages(request));
            }
            if (messages.isEmpty()) {
                throw new MessagingConfigException('No email messages were constructed.');
            }
            return Messaging.sendEmail(messages);
        }
    }

    public class CustomNotificationSender implements NotificationSender {
        public void send(List<NotificationRequest> requests) {
            if (requests == null || requests.isEmpty()) {
                throw new MessagingConfigException('At least one NotificationRequest is required.');
            }
            for (NotificationRequest request : requests) {
                sendNotificationRequest(request);
            }
        }
    }

    private static final EmailSender DEFAULT_EMAIL_SENDER = new DefaultEmailSender();
    private static final NotificationSender DEFAULT_NOTIFICATION_SENDER = new CustomNotificationSender();
    private static final Map<String, Id> NOTIFICATION_TYPE_CACHE = new Map<String, Id>();

    public static List<Messaging.SendEmailResult> sendEmail(EmailRequest request) {
        return sendEmail(new List<EmailRequest>{ request });
    }

    public static List<Messaging.SendEmailResult> sendEmail(List<EmailRequest> requests) {
        return sendEmail(requests, DEFAULT_EMAIL_SENDER);
    }

    public static List<Messaging.SendEmailResult> sendEmail(List<EmailRequest> requests, EmailSender sender) {
        if (sender == null) {
            throw new MessagingConfigException('EmailSender is required.');
        }
        return sender.send(requests);
    }

    public static void sendNotification(NotificationRequest request) {
        sendNotification(new List<NotificationRequest>{ request });
    }

    public static void sendNotification(List<NotificationRequest> requests) {
        sendNotification(requests, DEFAULT_NOTIFICATION_SENDER);
    }

    public static void sendNotification(List<NotificationRequest> requests, NotificationSender sender) {
        if (sender == null) {
            throw new MessagingConfigException('NotificationSender is required.');
        }
        sender.send(requests);
    }

    private static List<Messaging.SingleEmailMessage> buildEmailMessages(EmailRequest request) {
        validateEmailRequest(request);
        List<Messaging.SingleEmailMessage> messages = new List<Messaging.SingleEmailMessage>();
        if (request.toUserIds != null && !request.toUserIds.isEmpty()) {
            for (Id userId : request.toUserIds) {
                Messaging.SingleEmailMessage message = buildEmailMessage(request);
                message.setTargetObjectId(userId);
                messages.add(message);
            }
            return messages;
        }

        Messaging.SingleEmailMessage message = buildEmailMessage(request);
        if (request.targetObjectId != null) {
            message.setTargetObjectId(request.targetObjectId);
        }
        if (request.toAddresses != null && !request.toAddresses.isEmpty()) {
            message.setToAddresses(request.toAddresses);
        }
        if (request.ccAddresses != null && !request.ccAddresses.isEmpty()) {
            message.setCcAddresses(request.ccAddresses);
        }
        if (request.bccAddresses != null && !request.bccAddresses.isEmpty()) {
            message.setBccAddresses(request.bccAddresses);
        }
        messages.add(message);
        return messages;
    }

    private static Messaging.SingleEmailMessage buildEmailMessage(EmailRequest request) {
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        if (!String.isBlank(request.subject)) {
            message.setSubject(request.subject);
        }
        if (!String.isBlank(request.plainTextBody)) {
            message.setPlainTextBody(request.plainTextBody);
        }
        if (!String.isBlank(request.htmlBody)) {
            message.setHtmlBody(request.htmlBody);
        }
        if (request.templateId != null) {
            message.setTemplateId(request.templateId);
        }
        if (request.whatId != null) {
            message.setWhatId(request.whatId);
        }
        if (request.orgWideEmailAddressId != null) {
            message.setOrgWideEmailAddressId(request.orgWideEmailAddressId);
        }
        if (request.useSignature != null) {
            message.setUseSignature(request.useSignature);
        }
        if (request.saveAsActivity != null) {
            message.setSaveAsActivity(request.saveAsActivity);
        }
        if (!String.isBlank(request.replyTo)) {
            message.setReplyTo(request.replyTo);
        }
        if (!String.isBlank(request.senderDisplayName)) {
            message.setSenderDisplayName(request.senderDisplayName);
        }
        return message;
    }

    private static void validateEmailRequest(EmailRequest request) {
        if (request == null) {
            throw new MessagingConfigException('EmailRequest is required.');
        }
        Boolean hasRecipients =
            (request.toAddresses != null && !request.toAddresses.isEmpty()) ||
            (request.targetObjectId != null) ||
            (request.toUserIds != null && !request.toUserIds.isEmpty());
        if (!hasRecipients) {
            throw new MessagingConfigException('At least one recipient is required.');
        }
        Boolean hasTemplate = request.templateId != null;
        Boolean hasBody = !String.isBlank(request.plainTextBody) || !String.isBlank(request.htmlBody);
        if (!hasTemplate && !hasBody) {
            throw new MessagingConfigException('Email body or template is required.');
        }
        if (!hasTemplate && String.isBlank(request.subject)) {
            throw new MessagingConfigException('Email subject is required when no template is used.');
        }
        if (hasTemplate && request.targetObjectId == null &&
            (request.toUserIds == null || request.toUserIds.isEmpty())) {
            throw new MessagingConfigException('Template emails require a target object id.');
        }
    }

    private static void sendNotificationRequest(NotificationRequest request) {
        validateNotificationRequest(request);
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle(request.title);
        notification.setBody(request.body);
        if (request.senderId != null) {
            notification.setSenderId(request.senderId);
        }
        if (request.targetId != null) {
            notification.setTargetId(request.targetId);
        }
        notification.setNotificationTypeId(resolveNotificationTypeId(request));
        notification.send(request.recipientUserIds);
    }

    private static void validateNotificationRequest(NotificationRequest request) {
        if (request == null) {
            throw new MessagingConfigException('NotificationRequest is required.');
        }
        if (String.isBlank(request.title)) {
            throw new MessagingConfigException('Notification title is required.');
        }
        if (String.isBlank(request.body)) {
            throw new MessagingConfigException('Notification body is required.');
        }
        if (request.recipientUserIds == null || request.recipientUserIds.isEmpty()) {
            throw new MessagingConfigException('At least one notification recipient is required.');
        }
        if (request.notificationTypeId == null && String.isBlank(request.notificationTypeDeveloperName)) {
            throw new MessagingConfigException('Notification type id or developer name is required.');
        }
    }

    private static Id resolveNotificationTypeId(NotificationRequest request) {
        if (request.notificationTypeId != null) {
            return request.notificationTypeId;
        }
        String developerName = request.notificationTypeDeveloperName;
        if (NOTIFICATION_TYPE_CACHE.containsKey(developerName)) {
            return NOTIFICATION_TYPE_CACHE.get(developerName);
        }
        List<CustomNotificationType> rows = [
            SELECT Id
            FROM CustomNotificationType
            WHERE DeveloperName = :developerName
            LIMIT 1
        ];
        if (rows.isEmpty()) {
            throw new MessagingConfigException('No CustomNotificationType found for ' + developerName + '.');
        }
        Id typeId = rows[0].Id;
        NOTIFICATION_TYPE_CACHE.put(developerName, typeId);
        return typeId;
    }
}
