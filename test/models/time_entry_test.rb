require "test_helper"

class TimeEntryTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
    @other = @project.cards.create!(title: "Notas atrasam", area: @project.areas.first)
  end

  test "um cronômetro aberto por pessoa: ligar outro fecha o anterior" do
    # Hora parada no segundo cheio: sem ela, a fração de segundo arredonda para 7201.
    freeze_time
    first = travel_to(2.hours.ago) { TimeEntry.start!(user: users(:one), card: @card, via: "card") }
    second = TimeEntry.start!(user: users(:one), card: @other)
    assert_not first.reload.running?
    assert_equal 2 * 3600, first.seconds
    assert second.running?
    assert_equal [ second ], users(:one).time_entries.running.to_a
    assert_equal "card", first.via
  end

  test "o banco também barra dois abertos" do
    TimeEntry.start!(user: users(:one), card: @card)
    assert_raises(ActiveRecord::RecordNotUnique) { TimeEntry.create!(user: users(:one), card: @other, started_at: Time.current) }
  end

  test "fim antes do início e pessoa de fora não valem" do
    entry = @card.time_entries.new(user: users(:one), started_at: Time.current, ended_at: 1.hour.ago, source: "manual")
    assert_not entry.valid?
    assert entry.errors.of_kind?(:ended_at, :before_start)
    outsider = User.create!(name: "Fora", email_address: "fora@example.com", password: "password12345")
    assert_not @card.time_entries.new(user: outsider, started_at: Time.current, source: "manual").valid?
  end

  test "permissão: lança quem não é leitor; edita só quem lançou" do
    entry = @card.time_entries.create!(user: users(:one), started_at: 1.hour.ago, ended_at: Time.current, source: "manual")
    assert Permission.new(users(:one), @project).can_track?(@card)
    assert_not Permission.new(users(:two), @project).can_track?(@card)
    assert Permission.new(users(:one), @project).can_edit_time?(entry)
    assert_not Permission.new(users(:two), @project).can_edit_time?(entry)
  end

  test "dia no futuro de Brasília não vale" do
    travel_to Time.utc(2026, 3, 3, 2, 30) do
      entry = @card.time_entries.new(user: users(:one), source: "manual", duration: "1h", day: "2026-03-03")
      assert_not entry.valid?
      assert entry.errors.of_kind?(:day, :in_future)
      assert_equal "Dia não pode ser no futuro", entry.errors.full_messages.first
      assert @card.time_entries.new(user: users(:one), source: "manual", duration: "1h", day: "2026-03-02").valid?
    end
  end
end
