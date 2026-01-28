class ApplicationMailer < ActionMailer::Base
  default from: "no-reply@isp-provisioner.test"
  layout "mailer"
end
