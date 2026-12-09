require "rails_helper"

RSpec.describe User, type: :model do
  describe "signup (membership rule A)" do
    it "founds a new studio as its first admin" do
      user = User.new(email: "founder@example.com", password: "hunter22",
                      studio_name: "Fresh Tabletop Co.")
      expect(user).to be_valid
      user.save!
      expect(user.role).to eq(User::STUDIO_ADMIN)
      expect(user.studio.name).to eq("Fresh Tabletop Co.")
    end

    it "joins an existing studio as a playtester (case-insensitive)" do
      studio!("Neon Dice Co.")
      user = User.new(email: "late@example.com", password: "hunter22",
                      studio_name: "neon dice co.")
      user.save!
      expect(user.role).to eq(User::PLAYTESTER)
      expect(user.studio.name).to eq("Neon Dice Co.")
    end

    it "requires a studio name" do
      user = User.new(email: "nameless@example.com", password: "hunter22", studio_name: "")
      expect(user).not_to be_valid
      expect(user.errors[:studio_name]).not_to be_empty
    end
  end

  describe "roles" do
    it "accepts only known roles" do
      user = User.new(email: "r@example.com", password: "hunter22",
                      studio_name: "Role Studio")
      user.role = User::ARBITER
      expect(user).to be_valid
      user.role = 99
      expect(user).not_to be_valid
    end

    it "requires a role" do
      studio = studio!("Role Studio")
      user = User.new(email: "norole@example.com", password: "hunter22", studio: studio, role: nil)
      expect(user).not_to be_valid
    end

    it "names every valid role" do
      expect(User.new(role: User::PLAYTESTER).role_name).to eq("playtester")
      expect(User.new(role: User::ARBITER).role_name).to eq("arbiter")
      expect(User.new(role: User::STUDIO_ADMIN).role_name).to eq("studio_admin")
    end

    # The competing insert commits on its own connection. The fixture
    # transaction would hide that row from the rescue lookup.
    describe "when two signups insert the same studio" do
      self.use_transactional_tests = false

      it "joins the studio when another signup wins the insert after the lookup" do
        name = nil
        user = nil
        expect(User.connection.open_transactions).to eq(0)

        name = "Race Table #{SecureRandom.hex(4)}"
        user = User.new(email: "race-#{SecureRandom.hex(4)}@example.com",
                        password: "hunter22", studio_name: name)
        lookups = 0
        callback = lambda do |_event, _start, _finish, _id, payload|
          sql = payload[:sql].to_s
          next unless sql.match?(/select/i) && sql.match?(/studios/i) && sql.match?(/lower/i)

          lookups += 1
          next unless lookups == 2

          # A pool connection is enlisted in the signup transaction, so its
          # insert would roll back with the unique-violation savepoint.
          insert_committed_studio(name)
        end

        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          expect(user.save).to eq(true)
        end

        expect(user.role).to eq(User::PLAYTESTER)
        expect(user.studio.name).to eq(name)
        expect(Studio.where("LOWER(name) = ?", name.downcase).count).to eq(1)
      ensure
        # These rows are committed on a separate connection and are not
        # covered by RSpec's transaction. Remove every possible row from
        # this example so later examples never inherit it.
        User.where(email: user&.email).delete_all if user&.email
        Studio.where(<<~SQL, name: name.to_s.downcase).delete_all if name
          LOWER(name) = :name OR LOWER(name) LIKE 'race table %'
        SQL
      end

      it "joins the studio when another signup commits before studio validation" do
        name = nil
        user = nil
        expect(User.connection.open_transactions).to eq(0)

        name = "Race Table #{SecureRandom.hex(4)}"
        user = User.new(email: "race-#{SecureRandom.hex(4)}@example.com",
                        password: "hunter22", studio_name: name)
        lookups = 0
        callback = lambda do |_event, _start, _finish, _id, payload|
          sql = payload[:sql].to_s
          next unless sql.match?(/select/i) && sql.match?(/studios/i) && sql.match?(/lower/i)

          lookups += 1
          next unless lookups == 1

          # The lookup above saw nothing. A competing signup now commits that
          # name, so Studio.create!'s uniqueness validation rejects our row
          # before the INSERT (RecordInvalid, not RecordNotUnique).
          insert_committed_studio(name)
        end

        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
          expect(user.save).to eq(true)
        end

        expect(user.role).to eq(User::PLAYTESTER)
        expect(user.studio.name).to eq(name)
        expect(Studio.where("LOWER(name) = ?", name.downcase).count).to eq(1)
      ensure
        User.where(email: user&.email).delete_all if user&.email
        Studio.where(<<~SQL, name: name.to_s.downcase).delete_all if name
          LOWER(name) = :name OR LOWER(name) LIKE 'race table %'
        SQL
      end
    end

    it "keeps a joining registrant as a playtester when they post an admin role" do
      studio!("Neon Dice Co.")
      user = User.new(email: "late@example.com", password: "hunter22",
                      studio_name: "Neon Dice Co.", role: User::STUDIO_ADMIN)
      user.save!
      expect(user.role).to eq(User::PLAYTESTER)
      expect(user.studio.name).to eq("Neon Dice Co.")
    end
  end

  def insert_committed_studio(name)
    pg = PG.connect(**test_pg_config)
    pg.exec_params(
      "INSERT INTO studios (name, created_at, updated_at) VALUES ($1, NOW(), NOW())",
      [name]
    )
  ensure
    pg&.close
  end

  def test_pg_config
    hash = ActiveRecord::Base.connection_db_config.configuration_hash
    {
      host: hash[:host].presence || "localhost",
      dbname: hash[:database],
      user: hash[:username],
      password: hash[:password],
      port: hash[:port]
    }.compact
  end
end