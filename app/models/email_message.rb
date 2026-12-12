require "active_model"

class EmailMessage
  include ActiveModel::API

  # rubocop:disable-next Layout/LineLength
  EMAIL_REGEX =
    %r{\A[a-z0-9_.!\-\#$%&'*+/=?^`{|}~]+@[a-z0-9][a-z0-9\-.]{1,62}[a-z0-9]\.[a-z]{1,20}\z}i

  RETURN_SUBJECT = "Response from Task Shipper".freeze

  attr_accessor :name, :return_email, :body, :title, :loaded_at

  validates :name, presence: true, length: { maximum: 150 }
  validates :return_email, presence: true, length: { maximum: 150 },
                           format: EMAIL_REGEX
  validates :body, presence: true, length: { maximum: 1000 }
  validates :loaded_at, presence: true

  def deliver?
    return false unless valid?

    delivery.deliver
    true
  end

  def honeypot_activated?
    return true unless blank?(title)

    false
  end

  def submitted_too_quickly?
    return true unless blank?(loaded_at) ||
                       (Time.now.utc - Time.parse(loaded_at) > 3)

    false
  end

  private

    def delivery
      mail = Mail.new do
        to ENV.fetch("EMAIL_ADDRESS")
        subject "Message from Task Shipper Website"
        from "TS <#{ENV.fetch('EMAIL_USERNAME')}>"
        content_type "text/html; charset=UTF-8"
      end

      mail["body"] = mail_body

      setup_delivery_method(mail)
      mail
    end

    def setup_delivery_method(mail)
      mail.delivery_method :smtp,
                           address: ENV.fetch("EMAIL_HOST"),
                           port: ENV.fetch("EMAIL_PORT", 587),
                           domain: ENV.fetch("EMAIL_DOMAIN"),
                           user_name: ENV.fetch("EMAIL_USERNAME"),
                           password: ENV.fetch("EMAIL_PASSWORD"),
                           authentication: "plain",
                           enable_starttls_auto: true
    end

    def blank?(value)
      value.nil? || value.empty?
    end

    def mail_body
      <<~BODY
        <h1>Task Shipper</h1>

        <p>New message from website:</p>

        <blockquote>#{body}</blockquote>

        <p>#{name} <#{return_email}></p>

        <p>
          <a href="mailto:#{reply_href}">Send reply</a>
        </p>
      BODY
    end

    def reply_href
      "#{return_email}?subject=#{ERB::Util.url_encode(RETURN_SUBJECT)}" \
        "&body=#{ERB::Util.url_encode(reply_body)}"
    end

    def reply_body
      <<~BODY
        <p>
          On #{Time.now.strftime('%b %-d %Y, at %-l:%M %P')}, #{name} <#{return_email}> wrote:
        </p>

        <blockquote>#{body}</blockquote>
      BODY
    end
end
