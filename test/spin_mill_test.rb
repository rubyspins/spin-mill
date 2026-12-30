require "spin_mill"

# Plain Ruby model mimicking Spinoff::Model's Hash initializer and #save persistence.
class FakeUser
  @next_id = 0
  def self.next_id = (@next_id += 1)
  def self.reset_ids! = (@next_id = 0)

  attr_accessor :id, :email, :name, :role, :active, :saved

  def initialize(values = nil)
    attrs = values || {}
    @id = attrs[:id]
    @email = attrs[:email]
    @name = attrs[:name]
    @role = attrs[:role]
    @active = attrs.key?(:active) ? attrs[:active] : true
    @saved = false
  end

  def save
    @id ||= FakeUser.next_id
    @saved = true
    self
  end
end

class FakePost
  @next_id = 0
  def self.next_id = (@next_id += 1)
  def self.reset_ids! = (@next_id = 0)

  attr_accessor :id, :user_id, :title, :published, :comments, :saved

  def initialize(user_id: nil, title: "", published: false)
    @id = nil
    @user_id = user_id
    @title = title
    @published = published
    @comments = []
    @saved = false
  end

  def save
    @id ||= FakePost.next_id
    @saved = true
    self
  end
end

puts "version=#{SpinMill::VERSION}"
SpinMill.reset!
FakeUser.reset_ids!
FakePost.reset_ids!

# 1. attributes_for, build, create, static values, lazy blocks, sequences, traits
counter = 0
SpinMill.sequence(:slug, 10) { |n| "slug-#{n}" }

SpinMill.define(:user, class: FakeUser) do |f|
  f.sequence(:email) { |n| "user#{n}@example.com" }
  f.attr(:name) do
    counter += 1
    "Alice #{counter}"
  end
  f.attr(:role, "member")
  f.attr(:active, true)

  f.trait(:admin) { |t| t.attr(:role, "admin") }
  f.trait(:inactive) { |t| t.attr(:active, false) }
  f.trait(:renamed) { |t| t.attr(:name, "TraitName") }
end

# Parent factory inheritance
SpinMill.define(:staff_user, parent: :user) do |f|
  f.attr(:role, "staff")
end

# belongs_to association, transients, after_build / after_create hooks
SpinMill.define(:post, class: FakePost) do |f|
  f.belongs_to(:user, factory: :user, foreign_key: :user_id)
  f.sequence(:title) { |n| "Post #{n}" }
  f.attr(:published, true)
  f.transient(:with_comments, 0)
  f.after_create do |post, tr|
    tr[:with_comments].times { |i| post.comments << "comment-#{i + 1}" }
  end
end

# Custom build_with / save_with hooks
saved_log = []
custom_save = lambda do |u|
  saved_log << u.email
  u.id = 999
  u
end
SpinMill.define(:custom_user, parent: :user, save_with: custom_save) do |f|
  f.attr(:role, "custom")
end

attrs = SpinMill.attributes_for(:user)
puts "attrs=#{attrs[:email]}|#{attrs[:name]}|#{attrs[:role]}|#{attrs[:active]}"

built = SpinMill.build(:user, :admin, :inactive)
puts "built=#{built.email}|#{built.role}|#{built.active}|saved=#{built.saved}"

# Multiple traits + override winning last
created = SpinMill.create(:user, :admin, :renamed, name: "Bob")
puts "created=#{created.id}|#{created.email}|#{created.name}|#{created.role}|saved=#{created.saved}"

# Parent inheritance + inherited trait
staff = SpinMill.create(:staff_user, :inactive)
puts "staff=#{staff.id}|#{staff.role}|#{staff.active}"

# Associations: auto-create when omitted, reuse when passed, explicit foreign_key
auto_post = SpinMill.create(:post, with_comments: 2)
puts "auto_post=#{auto_post.id}|user_id=#{auto_post.user_id}|title=#{auto_post.title}|comments=#{auto_post.comments.join(",")}"

reused_post = SpinMill.build(:post, user: created)
puts "reused_post=user_id=#{reused_post.user_id}|title=#{reused_post.title}|saved=#{reused_post.saved}"

fk_post = SpinMill.build(:post, user_id: 77)
puts "fk_post=user_id=#{fk_post.user_id}"

# build_list and create_list
list = SpinMill.create_list(:post, 3, user: created)
puts "list=#{list.map { |p| "#{p.id}:#{p.user_id}:#{p.title}" }.join(",")}"

# Custom save_with
custom = SpinMill.create(:custom_user, email: "c@example.com")
puts "custom=#{custom.id}|#{custom.role}|log=#{saved_log.join(",")}"

# Standalone sequence + rewind_sequences!
puts "seq_before=#{SpinMill.next(:slug)},#{SpinMill.next(:slug)}"
SpinMill.rewind_sequences!
puts "seq_after=#{SpinMill.next(:slug)}|#{SpinMill.attributes_for(:user)[:email]}"

# Error cases
def refusal
  yield
  "missed"
rescue SpinMill::Error => e
  "#{e.class}:#{e.message}"
end

puts "err_factory=#{refusal { SpinMill.build(:missing) }}"
puts "err_trait=#{refusal { SpinMill.build(:user, :ghost) }}"
puts "err_seq=#{refusal { SpinMill.next(:missing_seq) }}"

# Derived lazy attr blocks (arity 1 & 2), build_list, after_build before save, build_with:, nil belongs_to, cyclic parent
hook_order = []
SpinMill.define(:derived_user, class: FakeUser) do |f|
  f.transient(:tag, "vip")
  f.attr(:name, "Ada")
  f.attr(:email) { |a| "#{a[:name].downcase}@example.com" }
  f.attr(:role) { |a, tr| "#{a[:name].downcase}-#{tr[:tag]}" }
  f.after_build { |u, _tr| hook_order << "build:#{u.saved}" }
  f.after_create { |u, _tr| hook_order << "create:#{u.saved}" }
end
derived = SpinMill.create(:derived_user, tag: "core")
puts "derived=#{derived.email}|#{derived.role}|hooks=#{hook_order.join(",")}"

built_list = SpinMill.build_list(:user, 2)
puts "build_list=#{built_list.map { |u| "#{u.email}:#{u.saved}" }.join(",")}"

SpinMill.define(:pair_user, class: FakeUser, build_with: ->(a) { FakeUser.new({ name: "built:#{a[:name]}", role: a[:role] }) }) do |f|
  f.attr(:name, "Lin")
  f.attr(:role, "guest")
end
built_custom = SpinMill.build(:pair_user)
puts "build_with=#{built_custom.name}|#{built_custom.role}"

nil_assoc = SpinMill.create(:post, user: nil)
puts "nil_assoc=#{nil_assoc.user_id.inspect}"

SpinMill.define(:cycle_a, class: FakeUser) { |f| f.attr(:name, "A") }
SpinMill.define(:cycle_b, parent: :cycle_a) { |f| f.attr(:name, "B") }
SpinMill.define(:cycle_a, parent: :cycle_b) { |f| f.attr(:name, "A") }
cycle_err = begin
  SpinMill.build(:cycle_a)
  "missed"
rescue ArgumentError => e
  e.message
end
puts "cycle_err=#{cycle_err}"

# A trait or child changes what other attributes derive from; each value is worked out once, for the last declaration
SpinMill.reset!
FakeUser.reset_ids!
FakePost.reset_ids!
SpinMill.define(:person, class: FakeUser) do |f|
  f.attr(:email) { |a| "#{a[:name].downcase}@example.com" }
  f.attr(:name, "Ada")
  f.sequence(:role) { |n| "role-#{n}" }
  f.transient(:tag, "base")
  f.after_build { |user, tr| user.active = tr[:tag] }
  f.trait(:bob) { |t| t.attr(:name, "Bob") }
  f.trait(:boss) { |t| t.attr(:role, "boss") }
end
SpinMill.define(:kid, parent: :person) do |f|
  f.attr(:name, "Kid")
  f.transient(:tag, "kid")
end
puts "derived_trait=#{SpinMill.build(:person, :bob, :boss).email} derived_child=#{SpinMill.build(:kid, :boss).email}"
puts "sequence_kept=#{SpinMill.build(:person).role}"
puts "transient_child=#{SpinMill.build(:kid).active} transient_passed=#{SpinMill.build(:kid, tag: "mine").active}"

# The last belongs_to of a name wins, nil means none, and build makes no other record
SpinMill.define(:note, class: FakePost) do |f|
  f.belongs_to(:user, factory: :person, foreign_key: :user_id)
  f.attr(:title) { |a| "for #{a[:user_id].inspect}" }
  f.trait(:by_kid) { |t| t.belongs_to(:user, factory: :kid, foreign_key: :user_id) }
end
note = SpinMill.create(:note, :by_kid)
puts "assoc_trait=#{note.user_id}|#{note.title}|next=#{FakeUser.next_id}"
puts "assoc_nil=#{SpinMill.create(:note, :by_kid, user: nil).title}|next=#{FakeUser.next_id}"
puts "assoc_build=#{SpinMill.build(:note).title}|next=#{FakeUser.next_id}"

# Defaults are copied, and mistakes are refused
class Unsaved < FakeUser
  def save = false
end
SpinMill.define(:tagged, class: FakeUser) { |f| f.attr(:name, ["a"]) }
SpinMill.build(:tagged).name << "leak"
puts "own_default=#{SpinMill.build(:tagged).name.inspect}"
SpinMill.define(:unsaved, class: Unsaved) { |f| f.attr(:name, "x") }
puts "err_unsaved=#{refusal { SpinMill.create(:unsaved) }}"
SpinMill.define(:typo, class: FakeUser) { |f| f.attr(:email) { |a| a[:nmae] } }
puts "err_attribute=#{refusal { SpinMill.build(:typo) }}"
SpinMill.define(:round, class: FakeUser) do |f|
  f.attr(:name) { |a| a[:email] }
  f.attr(:email) { |a| a[:name] }
end
puts "err_circular=#{refusal { SpinMill.build(:round) }}"
option_err = begin
  SpinMill.define(:odd, class: FakeUser, saves_with: nil) { |f| f.attr(:name, "x") }
  "missed"
rescue ArgumentError => e
  e.message
end
puts "err_option=#{option_err}"
SpinMill.sequence(:shared)
numbers = Array.new(4) { Thread.new { Array.new(200) { SpinMill.next(:shared) } } }.flat_map(&:value)
puts "threads=#{numbers.uniq.length}"
