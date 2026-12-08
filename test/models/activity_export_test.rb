require "test_helper"

class ActivityExportTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project
    planned_card(@project)
  end

  test "exportação confere e detecta adulteração" do
    data = JSON.parse(ActivityExport.new(@project).to_h.to_json)
    assert ActivityExport.verify(data).first

    data["entries"][1]["to_value"] = "Adulterado"
    ok, message = ActivityExport.verify(data)
    assert_not ok
    assert_match "2", message
  end

  test "assinatura de outra instalação não confere" do
    data = JSON.parse(ActivityExport.new(@project).to_h.to_json)
    data["signature"] = "0" * 64
    assert_not ActivityExport.verify(data).first
    assert ActivityExport.verify(data, check_signature: false).first
  end
end
