if %w[test development].include?(ENV.fetch("RACK_ENV"))
  require "dotenv"

  Dotenv.load(".env.#{ENV.fetch('RACK_ENV')}.local",
              ".env.#{ENV.fetch('RACK_ENV')}",
              ".env")
end

require "sinatra/content_for"

require_relative "models/email_message"
require_relative "helpers/layout_helper"
require_relative "helpers/forms_helper"

configure do
  set :app_file, "app/app"
  set :server, "puma"
  # assets not working on prod, trying configs
  set :static, true
  set :root, File.dirname(__FILE__)
  set :static_headers, {
    "x-static-asset" => "served-by-sinatra"
  }
  set :public_folder, File.join(File.dirname(__FILE__), "public")
end

class WebTaskShipper < Sinatra::Application
  helpers LayoutHelper, FormsHelper

  get "/" do
    erb :index, layout: false
  end

  get "/workflows" do
    @title = "Status Workflows"
    erb :workflows
  end

  get "/features" do
    @title = "Features"
    erb :features
  end

  get "/about" do
    @title = "About"
    @email_message = EmailMessage.new
    erb :about
  end

  get "/contact" do
    # TODO: add captcha if neccessary https://www.hcaptcha.com/
    @title = "Contact"
    @email_message = EmailMessage.new
    erb :contact
  end

  get "/contact/success" do
    @title = "Contact"
    erb :contact_success
  end

  post "/contact" do
    @email_message = EmailMessage.new(contact_message_params)

    if @email_message.valid? && (prevent_delivery? || @email_message.deliver?)
      redirect "/contact/success"
    else
      erb :contact
    end
  rescue Errno::ECONNREFUSED, KeyError => e
    logger.info "Contact form has invalid configs: #{e}"
    redirect "/contact/success"
  end

  private

    def contact_message_params
      { name: params[:contact][:name],
        return_email: params[:contact][:return_email],
        body: params[:contact][:body],
        title: params[:contact][:title],
        loaded_at: params[:contact][:loaded_at] }
    end

    def prevent_delivery?
      if @email_message.honeypot_activated?
        logger.info "Contact form honeypot activated for IP: #{request.ip}"
        return true
      elsif @email_message.submitted_too_quickly?
        logger.info "Contact form submitted too quickly for IP: #{request.ip}"
        return true
      end

      false
    end
end
