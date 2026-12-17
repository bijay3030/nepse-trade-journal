# App-wide key/value settings that must survive restarts.
class AppSetting < ApplicationRecord
  validates :key, presence: true, uniqueness: true

  def self.get(key) = find_by(key: key)&.value

  def self.set(key, value)
    upsert({ key: key, value: value&.to_s, created_at: Time.current, updated_at: Time.current }, unique_by: :key)
  end

  # A hash stored as JSON (background health records, see Maintenance::Health).
  def self.get_json(key)
    JSON.parse(get(key).to_s).with_indifferent_access
  rescue JSON::ParserError
    {}.with_indifferent_access
  end

  # Merges values into the stored hash; times are stored as ISO 8601 strings.
  def self.merge_json(key, values)
    merged = get_json(key).merge(values.transform_keys(&:to_s).transform_values { _1.respond_to?(:iso8601) ? _1.iso8601 : _1 })
    set(key, merged.to_json)
    merged
  end
end
