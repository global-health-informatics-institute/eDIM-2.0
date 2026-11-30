class ApplicationController < ActionController::Base
  # Prevent CSRF attacks by raising an exception.
  protect_from_forgery with: :exception
  before_action :check_logged_in, unless: :exempted_routes
  helper_method :current_user

  def print_and_redirect(print_url, redirect_url, message = "Printing label ...", show_next_button = false, patient_id = nil)
    @print_url = print_url
    @redirect_url = redirect_url
    @message = message

    render html: <<-HTML.html_safe
      <!DOCTYPE html>
      <html>
      <head>
        <title>Printing label ...</title>
        <meta charset="UTF-8">
        <style>
          body {
            margin: 0;
            height: 100vh;
            display: flex;
            align-items: center;      
            justify-content: center;
            font-family: Arial, sans-serif;
            background: #fff;
          }

          .message {
            font-size: 2.5rem;
            font-weight: bold;
            text-align: center;
          }
        </style>
      </head>
      <body>
        <div class="message">
          #{ERB::Util.html_escape(@message)}
          <p style="font-size:1.25rem; font-weight:normal;">
            <a href="#{ERB::Util.html_escape(@print_url)}">Print label again</a>
            &nbsp;|&nbsp;
            <a href="#{ERB::Util.html_escape(@redirect_url)}">Continue</a>
          </p>
        </div>

        <script>
          // Use the same top-level handoff as the manual print buttons.
          // Hidden frames can prevent the workstation's label handler opening.
          window.location.assign(#{ERB::Util.json_escape(@print_url.to_json)});
          setTimeout(function() {
            window.location.assign(#{ERB::Util.json_escape(@redirect_url.to_json)});
          }, 5000);
        </script>
      </body>
      </html>
    HTML
  end

  def current_user
    @current_user ||= User.find_by_username(session[:user]) if session[:user]
  end

  def anonymous_dispensation
    YAML.load_file("#{Rails.root}/config/application.yml")['allow_anonymous_dispense'] rescue false
  end
  protected

def check_logged_in
  if session[:user_id].blank?
    flash[:error] = "Your session has expired. Please login again."  
    respond_to do |format|
      format.html { redirect_to "/sessions/new" }
    end
  elsif session[:user_id].present?  
    begin
      User.current = User.find(session[:user_id])
      I18n.locale = User.current.language || I18n.default_locale
    rescue ActiveRecord::RecordNotFound
    
      session[:user_id] = nil
      flash[:error] = "Your session is no longer valid. Please login again."
      redirect_to "/sessions/new" and return
    end
  end
end


  def exempted_routes
    ['/sessions/new','/sessions/login','/sessions/logout','/time'].include?(request.env['PATH_INFO'])
  end
end
