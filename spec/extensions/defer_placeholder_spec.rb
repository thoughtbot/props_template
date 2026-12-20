require_relative "../support/helper"
require_relative "../support/rails_helper"

RSpec.describe "Props::Template deferment placeholders" do
  before do
    Rails.cache.clear
    @controller.request.path = "/some_url"
  end

  it "uses an empty obj when options are given without a placeholder" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(defer: [:auto, {}]) do
          json.foo 'bar'
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {}
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner", path: "outer.inner", type: "auto"}
      ]
    })
  end

  it "merges the key into a custom placeholder on auto deferred array elements" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, placeholder: {status: 'pending'}],
            key: :id
          }
          json.array! [{id: 1}, {id: 2}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {status: "pending", id: 1},
          {status: "pending", id: 2}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "auto"},
        {url: "/some_url?props_at=outer.inner.id%3D2", path: "outer.inner.id=2", type: "auto"}
      ]
    })
  end

  it "merges the key into the placeholder on manually deferred array elements" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: :manual,
            key: :id
          }
          json.array! [{id: 1}, {id: 2}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {id: 1},
          {id: 2}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "manual"},
        {url: "/some_url?props_at=outer.inner.id%3D2", path: "outer.inner.id=2", type: "manual"}
      ]
    })
  end

  it "raises when a keyed array element has a placeholder that isn't a Hash" do
    expect {
      render(<<~PROPS)
        json.outer do
          json.inner do
            opts = {
              defer: [:auto, placeholder: []],
              key: :id
            }
            json.array! [{id: 1}], opts do |item|
              json.foo 'bar'
            end
          end
        end
      PROPS
    }.to raise_error(ActionView::Template::Error, /placeholder must be a Hash when key: is set/)
  end
end
