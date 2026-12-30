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
